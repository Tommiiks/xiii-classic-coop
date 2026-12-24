# Collega i due PC senza indirizzi: il gioco parla con 127.0.0.1:7790, qui si porta tutto all'altro PC.
# Passa diretto da casa a casa se i router lo permettono, altrimenti dalla VPS. Con -Accendi avvia il ponte sulla
# VPS (serve la chiave SSH di chi la possiede): vive solo finche' questa finestra e' aperta.
param([switch]$Accendi, [switch]$SenzaGioco, [switch]$SoloVps, [int]$Locale = 7790, [int]$Gioco = 7777)
$ErrorActionPreference = 'Stop'
$conf = @("$PSScriptRoot\mod\ponte.txt", "$PSScriptRoot\..\ponte.txt") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (!$conf) { Write-Host 'ERRORE: manca mod\ponte.txt: estrai tutto lo zip in una cartella e riprova da li''.' -ForegroundColor Red; exit 1 }
$vps, $porta, $chiave = (Get-Content -LiteralPath $conf -TotalCount 1).Trim() -split ' '
$codice = ''
if ($Accendi) {
    $py = [IO.File]::ReadAllText("$PSScriptRoot\..\ponte.py").Replace('@CHIAVE@', $chiave).Replace('@PORTA@', $porta)
    $codice = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($py))
}
if (!$SenzaGioco -and !(Get-Process -Name XIII -ErrorAction SilentlyContinue)) {
    $global:LASTEXITCODE = 0
    & "$PSScriptRoot\Installa.ps1"
    if ($LASTEXITCODE) { exit 1 }
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using System.Text;

public static class Ponte {
    static readonly Stopwatch orologio = Stopwatch.StartNew();
    static double T { get { return orologio.Elapsed.TotalSeconds; } }
    static readonly string[] STUN = { "stun.l.google.com:19302", "stun.cloudflare.com:3478" };
    static readonly IPEndPoint chiunque = new IPEndPoint(IPAddress.Any, 0);
    static byte[] firma;
    static Socket fuori, locale, tcp;
    static IAsyncResult prova;
    static bool su;
    static byte[] coda = new byte[0];
    static EndPoint amico;
    static List<IPEndPoint> forse = new List<IPEndPoint>();
    static double sentito = -99, miSente = -99, visto = -99, riprova;
    static Process ssh;

    static Socket Udp(IPAddress a, int p) {
        Socket s = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        s.IOControl(-1744830452, new byte[4], null);    // "porta chiusa" dall'altra parte non e' un errore
        s.ReceiveBufferSize = 262144;
        s.Bind(new IPEndPoint(a, p));
        return s;
    }

    static byte[] Unisci(byte[] a, byte[] b, int da, int n) {
        byte[] r = new byte[a.Length + n];
        Buffer.BlockCopy(a, 0, r, 0, a.Length);
        Buffer.BlockCopy(b, da, r, a.Length, n);
        return r;
    }

    static void Invia(Socket s, byte[] m, EndPoint a) { try { s.SendTo(m, a); } catch (SocketException) { } }
    static void Diretto(byte[] m, EndPoint a) { Invia(fuori, Unisci(firma, m, 0, m.Length), a); }
    static bool Vicini { get { return T - sentito < 3 && T - miSente < 3; } }

    static void Giu() { if (tcp != null) tcp.Close(); tcp = null; prova = null; su = false; coda = new byte[0]; riprova = T + 2; }

    static void DallaVps(byte[] m) {
        try {
            if (su && tcp.Poll(0, SelectMode.SelectWrite))
                tcp.Send(Unisci(new byte[] { (byte)(m.Length >> 8), (byte)m.Length }, m, 0, m.Length));
        } catch (SocketException) { Giu(); }
    }

    static void Manda(char tipo, int porta, byte[] d, int n) {
        byte[] m = Unisci(new byte[] { (byte)tipo, (byte)(porta >> 8), (byte)porta }, d, 0, n);
        if (Vicini) Diretto(m, amico); else DallaVps(m);
    }

    static void Accendi(string vps, string codice) {
        ProcessStartInfo i = new ProcessStartInfo("ssh",
            "-T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=10 -o ServerAliveCountMax=3 " + vps +
            " \"python3 -uc 'import sys,base64;r=sys.stdin.buffer;r.readline();exec(base64.b64decode(r.readline()))'\"");
        i.UseShellExecute = false; i.RedirectStandardInput = true; i.RedirectStandardOutput = true;
        ssh = Process.Start(i);
        ssh.OutputDataReceived += delegate(object o, DataReceivedEventArgs e) { if (e.Data == "pronto") Console.WriteLine("Ponte acceso sulla VPS. Chiudi questa finestra per toglierlo."); };
        ssh.BeginOutputReadLine();
        Scrivi("\n" + codice + "\n");
    }

    static void Scrivi(string t) {
        try { byte[] b = Encoding.ASCII.GetBytes(t); ssh.StandardInput.BaseStream.Write(b, 0, b.Length); ssh.StandardInput.BaseStream.Flush(); }
        catch (System.IO.IOException) { }
    }

    public static void Vai(string vps, int porta, string chiave, string codice, int mia, int gioco, bool soloVps) {
        firma = Encoding.ASCII.GetBytes(chiave.Substring(0, 16));
        fuori = Udp(IPAddress.Any, 0);
        try { locale = Udp(IPAddress.Loopback, mia); }
        catch (SocketException) { Console.WriteLine("Il ponte e' gia' aperto in un'altra finestra."); return; }
        Dictionary<int, Socket> verso = new Dictionary<int, Socket>();      // porta dell'amico -> presa verso il mio gioco
        Dictionary<int, double> uso = new Dictionary<int, double>();
        HashSet<int> mie = new HashSet<int>();                              // porte da cui il mio gioco ha chiamato
        byte[] b = new byte[65536], id = Guid.NewGuid().ToByteArray();
        string pubblico = "", casa = "", stato = "";
        double tE = 0, tP = 0, tS = 0, tB = 0, tSsh = 0;
        int nStun = 0;

        while (true) {
            double ora = T;
            if (codice != "") {
                if (ssh == null || ssh.HasExited) {
                    if (ora >= tSsh) { if (ssh != null) Console.WriteLine("Collegamento alla VPS caduto: riprovo."); Accendi(vps, codice); tSsh = ora + 5; }
                } else if (ora >= tB) { tB = ora + 10; Scrivi("\n"); }
            }
            if (tcp == null && ora >= riprova) {
                tcp = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
                tcp.NoDelay = true; tcp.SendTimeout = 2000; riprova = ora + 8;
                prova = tcp.BeginConnect(IPAddress.Parse(vps), porta, null, null);
            }
            if (prova != null && prova.IsCompleted) {
                try { tcp.EndConnect(prova); prova = null; tcp.Send(Encoding.ASCII.GetBytes(chiave + (codice != "" ? "A" : "B"))); su = true; tE = 0; visto = -99; }
                catch (SocketException) { Giu(); }
            } else if (prova != null && ora >= riprova) Giu();
            if (!soloVps && ora >= tS) {        // chiede a un server STUN con che indirizzo mi vedono da fuori
                tS = ora + (pubblico == "" ? 1 : 15);
                try {
                    string[] s = STUN[nStun++ % 2].Split(':');
                    IPAddress a = Array.Find(Dns.GetHostAddresses(s[0]), x => x.AddressFamily == AddressFamily.InterNetwork);
                    IPEndPoint e = new IPEndPoint(a, int.Parse(s[1]));
                    byte[] q = new byte[20]; q[1] = 1; q[4] = 0x21; q[5] = 0x12; q[6] = 0xA4; q[7] = 0x42;
                    Buffer.BlockCopy(id, 0, q, 8, 12); Invia(fuori, q, e);
                    using (Socket c = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp)) {
                        c.Connect(e); casa = ((IPEndPoint)c.LocalEndPoint).Address + ":" + ((IPEndPoint)fuori.LocalEndPoint).Port;
                    }
                } catch (SocketException) { }
            }
            if (su && ora >= tE) { tE = ora + 2; DallaVps(Encoding.ASCII.GetBytes("E" + pubblico + " " + casa)); }
            if (!soloVps && ora >= tP) {
                tP = ora + .5;
                byte[] p = { (byte)'P', (byte)(ora - sentito < 3 ? 1 : 0) };
                if (ora - sentito < 3) Diretto(p, amico); else foreach (IPEndPoint e in forse) Diretto(p, e);
            }
            string nuovo = Vicini ? "Amico collegato, linea diretta." : ora - visto < 6 ? "Amico collegato, si passa dalla VPS." : su ? "Aspetto l'amico..." : "Cerco il ponte...";
            if (nuovo != stato && ora > 3) { stato = nuovo; Console.WriteLine(DateTime.Now.ToString("HH:mm:ss ") + stato); }

            List<Socket> l = new List<Socket>(verso.Values); l.Add(fuori); l.Add(locale); if (su) l.Add(tcp);
            Socket.Select(l, null, null, 50000);
            foreach (Socket s in l) {
                EndPoint da = chiunque; int n;
                try { n = s == tcp ? tcp.Receive(b) : s.ReceiveFrom(b, ref da); }
                catch (SocketException) { if (s == tcp) Giu(); continue; }
                if (s == tcp) {
                    if (n == 0) { Giu(); continue; }
                    coda = Unisci(coda, b, 0, n);
                    int i = 0;
                    while (coda.Length - i >= 2) {
                        int k = coda[i] << 8 | coda[i + 1];
                        if (coda.Length - i - 2 < k) break;
                        byte[] m = new byte[k]; Buffer.BlockCopy(coda, i + 2, m, 0, k); i += 2 + k;
                        Arriva(m, gioco, verso, uso, mie);
                    }
                    coda = Unisci(new byte[0], coda, i, coda.Length - i);
                } else if (s == locale) {
                    int p = ((IPEndPoint)da).Port; mie.Add(p); Manda('C', p, b, n);
                } else if (s == fuori) {
                    if (n >= 32 && b[0] == 1 && b[1] == 1 && b[8] == id[0] && b[9] == id[1] && b[10] == id[2] && b[11] == id[3]) {
                        for (int i = 20; i + 12 <= n; i += 4 + ((b[i + 2] << 8 | b[i + 3]) + 3 & ~3))
                            if (b[i] == 0 && b[i + 1] == 0x20 && b[i + 5] == 1)
                                pubblico = (b[i + 8] ^ 0x21) + "." + (b[i + 9] ^ 0x12) + "." + (b[i + 10] ^ 0xA4) + "." + (b[i + 11] ^ 0x42) + ":" + ((b[i + 6] ^ 0x21) << 8 | b[i + 7] ^ 0x12);
                        continue;
                    }
                    bool mio = !soloVps && n > 17;
                    for (int i = 0; mio && i < 16; i++) mio = b[i] == firma[i];
                    if (!mio) continue;
                    amico = da; sentito = T;
                    if (b[16] == 'P') { if (b[17] == 1) miSente = T; }
                    else { byte[] m = new byte[n - 16]; Buffer.BlockCopy(b, 16, m, 0, n - 16); Arriva(m, gioco, verso, uso, mie); }
                } else
                    foreach (KeyValuePair<int, Socket> v in verso) if (v.Value == s) { Manda('S', v.Key, b, n); break; }
            }
            foreach (int p in new List<int>(verso.Keys)) if (T - uso[p] > 120) { verso[p].Close(); verso.Remove(p); }
        }
    }

    static void Arriva(byte[] m, int gioco, Dictionary<int, Socket> verso, Dictionary<int, double> uso, HashSet<int> mie) {
        if (m.Length < 1) return;
        if (m[0] == 'E') {
            visto = T; forse.Clear();
            foreach (string x in Encoding.ASCII.GetString(m, 1, m.Length - 1).Split(' ')) {
                string[] q = x.Split(':'); IPAddress a; ushort p;
                if (q.Length == 2 && IPAddress.TryParse(q[0], out a) && ushort.TryParse(q[1], out p) && p > 0) forse.Add(new IPEndPoint(a, p));
            }
            return;
        }
        if (m.Length < 4) return;
        int porta = m[1] << 8 | m[2]; Socket s;
        byte[] d = Unisci(new byte[0], m, 3, m.Length - 3);
        if (m[0] == 'S' && mie.Contains(porta)) Invia(locale, d, new IPEndPoint(IPAddress.Loopback, porta));
        if (m[0] != 'C') return;
        if (!verso.TryGetValue(porta, out s)) {
            if (verso.Count >= 32) return;
            verso[porta] = s = Udp(IPAddress.Loopback, 0);      // una presa per porta: il gioco distingue chi rientra
        }
        uso[porta] = T;
        Invia(s, d, new IPEndPoint(IPAddress.Loopback, gioco));
    }
}
'@

if (!$SenzaGioco) {
    if (!(Get-Process -Name XIII -ErrorAction SilentlyContinue)) { Start-Process 'steam://rungameid/1170760' }
    Write-Host "`nNel gioco: Multigiocatore, Campagna in due. Uno preme OSPITA, l'altro UNISCITI: l'indirizzo e' gia' scritto."
    Write-Host 'Lascia aperta questa finestra finche'' giocate.'
}
[Ponte]::Vai($vps, [int]$porta, $chiave, $codice, $Locale, $Gioco, [bool]$SoloVps)
