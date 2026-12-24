# Connects the two PCs without typing addresses: the game talks to 127.0.0.1:7790, and this carries everything to the other PC.
# Goes straight from home to home if the routers allow it, otherwise through the server. With -StartServer it starts the bridge
# on the server (this needs its owner's SSH key): it lives only while this window is open.
param([switch]$StartServer, [switch]$NoGame, [switch]$ServerOnly, [int]$Local = 7790, [int]$Game = 7777)
$ErrorActionPreference = 'Stop'
$conf = @("$PSScriptRoot\mod\bridge.txt", "$PSScriptRoot\..\bridge.txt") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (!$conf) { Write-Host 'ERROR: bridge.txt is missing: see docs\BRIDGE.md.' -ForegroundColor Red; exit 1 }
$server, $port, $key = (Get-Content -LiteralPath $conf -TotalCount 1).Trim() -split ' '
$code = ''
if ($StartServer) {
    $py = [IO.File]::ReadAllText("$PSScriptRoot\..\bridge.py").Replace('@KEY@', $key).Replace('@PORT@', $port)
    $code = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($py))
}
if (!$NoGame -and !(Get-Process -Name XIII -ErrorAction SilentlyContinue)) {
    $global:LASTEXITCODE = 0
    & "$PSScriptRoot\Install.ps1"
    if ($LASTEXITCODE) { exit 1 }
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using System.Text;

public static class Bridge {
    static readonly Stopwatch clock = Stopwatch.StartNew();
    static double T { get { return clock.Elapsed.TotalSeconds; } }
    static readonly string[] STUN = { "stun.l.google.com:19302", "stun.cloudflare.com:3478" };
    static readonly IPEndPoint anyone = new IPEndPoint(IPAddress.Any, 0);
    static byte[] signature;
    static Socket outside, local, tcp;
    static IAsyncResult attempt;
    static bool up;
    static byte[] buffer = new byte[0];
    static EndPoint friend;
    static List<IPEndPoint> candidates = new List<IPEndPoint>();
    static double heard = -99, hearsMe = -99, seen = -99, retryAt;
    static Process ssh;

    static Socket Udp(IPAddress a, int p) {
        Socket s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        s.IOControl(-1744830452, new byte[4], null);    // "port closed" on the other side is not an error
        s.ReceiveBufferSize = 262144;
        s.Bind(new IPEndPoint(a, p));
        return s;
    }

    static byte[] Join(byte[] a, byte[] b, int src, int n) {
        byte[] r = new byte[a.Length + n];
        Buffer.BlockCopy(a, 0, r, 0, a.Length);
        Buffer.BlockCopy(b, src, r, a.Length, n);
        return r;
    }

    static void Send(Socket s, byte[] m, EndPoint a) { try { s.SendTo(m, a); } catch (SocketException) { } }
    static void Direct(byte[] m, EndPoint a) { Send(outside, Join(signature, m, 0, m.Length), a); }
    static bool Linked { get { return T - heard < 3 && T - hearsMe < 3; } }

    static void Down() { if (tcp != null) tcp.Close(); tcp = null; attempt = null; up = false; buffer = new byte[0]; retryAt = T + 2; }

    static void ViaServer(byte[] m) {
        try {
            if (up && tcp.Poll(0, SelectMode.SelectWrite))
                tcp.Send(Join(new byte[] { (byte)(m.Length >> 8), (byte)m.Length }, m, 0, m.Length));
        } catch (SocketException) { Down(); }
    }

    static void Relay(char kind, int port, byte[] d, int n) {
        byte[] m = Join(new byte[] { (byte)kind, (byte)(port >> 8), (byte)port }, d, 0, n);
        if (Linked) Direct(m, friend); else ViaServer(m);
    }

    static void StartServer(string server, string code) {
        ProcessStartInfo i = new ProcessStartInfo("ssh",
            "-T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=10 -o ServerAliveCountMax=3 " + server +
            " \"python3 -uc 'import sys,base64;r=sys.stdin.buffer;r.readline();exec(base64.b64decode(r.readline()))'\"");
        i.UseShellExecute = false; i.RedirectStandardInput = true; i.RedirectStandardOutput = true;
        ssh = Process.Start(i);
        ssh.OutputDataReceived += delegate(object o, DataReceivedEventArgs e) { if (e.Data == "ready") Console.WriteLine("Bridge running on the server. Close this window to stop it."); };
        ssh.BeginOutputReadLine();
        Feed("\n" + code + "\n");
    }

    static void Feed(string t) {
        try { byte[] b = Encoding.ASCII.GetBytes(t); ssh.StandardInput.BaseStream.Write(b, 0, b.Length); ssh.StandardInput.BaseStream.Flush(); }
        catch (System.IO.IOException) { }
    }

    public static void Run(string server, int port, string key, string code, int myPort, int game, bool serverOnly) {
        signature = Encoding.ASCII.GetBytes(key.Substring(0, 16));
        outside = Udp(IPAddress.Any, 0);
        try { local = Udp(IPAddress.Loopback, myPort); }
        catch (SocketException) { Console.WriteLine("The bridge is already open in another window."); return; }
        Dictionary<int, Socket> toGame = new Dictionary<int, Socket>();      // friend's port -> socket towards my game
        Dictionary<int, double> lastUse = new Dictionary<int, double>();
        HashSet<int> myPorts = new HashSet<int>();                              // ports my game has called from
        byte[] b = new byte[65536], id = Guid.NewGuid().ToByteArray();
        string publicAddr = "", homeAddr = "", status = "";
        double tE = 0, tP = 0, tS = 0, tB = 0, tSsh = 0;
        int nStun = 0;

        while (true) {
            double now = T;
            if (code != "") {
                if (ssh == null || ssh.HasExited) {
                    if (now >= tSsh) { if (ssh != null) Console.WriteLine("Connection to the server lost: trying again."); StartServer(server, code); tSsh = now + 5; }
                } else if (now >= tB) { tB = now + 10; Feed("\n"); }
            }
            if (tcp == null && now >= retryAt) {
                tcp = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
                tcp.NoDelay = true; tcp.SendTimeout = 2000; retryAt = now + 8;
                attempt = tcp.BeginConnect(IPAddress.Parse(server), port, null, null);
            }
            if (attempt != null && attempt.IsCompleted) {
                try { tcp.EndConnect(attempt); attempt = null; tcp.Send(Encoding.ASCII.GetBytes(key + (code != "" ? "A" : "B"))); up = true; tE = 0; seen = -99; }
                catch (SocketException) { Down(); }
            } else if (attempt != null && now >= retryAt) Down();
            if (!serverOnly && now >= tS) {        // asks a STUN server which address I am seen with from outside
                tS = now + (publicAddr == "" ? 1 : 15);
                try {
                    string[] s = STUN[nStun++ % 2].Split(':');
                    IPAddress a = Array.Find(Dns.GetHostAddresses(s[0]), x => x.AddressFamily == AddressFamily.InterNetwork);
                    IPEndPoint e = new IPEndPoint(a, int.Parse(s[1]));
                    byte[] q = new byte[20]; q[1] = 1; q[4] = 0x21; q[5] = 0x12; q[6] = 0xA4; q[7] = 0x42;
                    Buffer.BlockCopy(id, 0, q, 8, 12); Send(outside, q, e);
                    using (Socket c = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp)) {
                        c.Connect(e); homeAddr = ((IPEndPoint)c.LocalEndPoint).Address + ":" + ((IPEndPoint)outside.LocalEndPoint).Port;
                    }
                } catch (SocketException) { }
            }
            if (up && now >= tE) { tE = now + 2; ViaServer(Encoding.ASCII.GetBytes("E" + publicAddr + " " + homeAddr)); }
            if (!serverOnly && now >= tP) {
                tP = now + .5;
                byte[] p = { (byte)'P', (byte)(now - heard < 3 ? 1 : 0) };
                if (now - heard < 3) Direct(p, friend); else foreach (IPEndPoint e in candidates) Direct(p, e);
            }
            string next = Linked ? "Friend connected, direct link." : now - seen < 6 ? "Friend connected, through the server." : up ? "Waiting for your friend..." : "Looking for the bridge...";
            if (next != status && now > 3) { status = next; Console.WriteLine(DateTime.Now.ToString("HH:mm:ss ") + status); }

            List<Socket> l = new List<Socket>(toGame.Values); l.Add(outside); l.Add(local); if (up) l.Add(tcp);
            Socket.Select(l, null, null, 50000);
            foreach (Socket s in l) {
                EndPoint src = anyone; int n;
                try { n = s == tcp ? tcp.Receive(b) : s.ReceiveFrom(b, ref src); }
                catch (SocketException) { if (s == tcp) Down(); continue; }
                if (s == tcp) {
                    if (n == 0) { Down(); continue; }
                    buffer = Join(buffer, b, 0, n);
                    int i = 0;
                    while (buffer.Length - i >= 2) {
                        int k = buffer[i] << 8 | buffer[i + 1];
                        if (buffer.Length - i - 2 < k) break;
                        byte[] m = new byte[k]; Buffer.BlockCopy(buffer, i + 2, m, 0, k); i += 2 + k;
                        Handle(m, game, toGame, lastUse, myPorts);
                    }
                    buffer = Join(new byte[0], buffer, i, buffer.Length - i);
                } else if (s == local) {
                    int p = ((IPEndPoint)src).Port; myPorts.Add(p); Relay('C', p, b, n);
                } else if (s == outside) {
                    if (n >= 32 && b[0] == 1 && b[1] == 1 && b[8] == id[0] && b[9] == id[1] && b[10] == id[2] && b[11] == id[3]) {
                        for (int i = 20; i + 12 <= n; i += 4 + ((b[i + 2] << 8 | b[i + 3]) + 3 & ~3))
                            if (b[i] == 0 && b[i + 1] == 0x20 && b[i + 5] == 1)
                                publicAddr = (b[i + 8] ^ 0x21) + "." + (b[i + 9] ^ 0x12) + "." + (b[i + 10] ^ 0xA4) + "." + (b[i + 11] ^ 0x42) + ":" + ((b[i + 6] ^ 0x21) << 8 | b[i + 7] ^ 0x12);
                        continue;
                    }
                    bool valid = !serverOnly && n > 17;
                    for (int i = 0; valid && i < 16; i++) valid = b[i] == signature[i];
                    if (!valid) continue;
                    friend = src; heard = T;
                    if (b[16] == 'P') { if (b[17] == 1) hearsMe = T; }
                    else { byte[] m = new byte[n - 16]; Buffer.BlockCopy(b, 16, m, 0, n - 16); Handle(m, game, toGame, lastUse, myPorts); }
                } else
                    foreach (KeyValuePair<int, Socket> v in toGame) if (v.Value == s) { Relay('S', v.Key, b, n); break; }
            }
            foreach (int p in new List<int>(toGame.Keys)) if (T - lastUse[p] > 120) { toGame[p].Close(); toGame.Remove(p); }
        }
    }

    static void Handle(byte[] m, int game, Dictionary<int, Socket> toGame, Dictionary<int, double> lastUse, HashSet<int> myPorts) {
        if (m.Length < 1) return;
        if (m[0] == 'E') {
            seen = T; candidates.Clear();
            foreach (string x in Encoding.ASCII.GetString(m, 1, m.Length - 1).Split(' ')) {
                string[] q = x.Split(':'); IPAddress a; ushort p;
                if (q.Length == 2 && IPAddress.TryParse(q[0], out a) && ushort.TryParse(q[1], out p) && p > 0) candidates.Add(new IPEndPoint(a, p));
            }
            return;
        }
        if (m.Length < 4) return;
        int port = m[1] << 8 | m[2]; Socket s;
        byte[] d = Join(new byte[0], m, 3, m.Length - 3);
        if (m[0] == 'S' && myPorts.Contains(port)) Send(local, d, new IPEndPoint(IPAddress.Loopback, port));
        if (m[0] != 'C') return;
        if (!toGame.TryGetValue(port, out s)) {
            if (toGame.Count >= 32) return;
            toGame[port] = s = Udp(IPAddress.Loopback, 0);      // one socket per port: the game can tell who rejoins
        }
        lastUse[port] = T;
        Send(s, d, new IPEndPoint(IPAddress.Loopback, game));
    }
}
'@

if (!$NoGame) {
    if (!(Get-Process -Name XIII -ErrorAction SilentlyContinue)) { Start-Process 'steam://rungameid/1170760' }
    Write-Host "`nIn the game: Multiplayer, Campaign for two. One presses HOST, the other JOIN: the address is already filled in."
    Write-Host 'Keep this window open while you play.'
}
[Bridge]::Run($server, [int]$port, $key, $code, $Local, $Game, [bool]$ServerOnly)
