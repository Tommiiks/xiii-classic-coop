#!/usr/bin/perl
# Like Windows/Bridge.ps1, for the Mac: the game talks to 127.0.0.1:7790, and this carries everything to the other PC.
# Usage: bridge.pl bridge.txt [local port] [game port] [serveronly]
use strict; use warnings;
use Socket; use IO::Select; use IO::Socket::INET; use Time::HiRes 'time';
$| = 1; $SIG{PIPE} = 'IGNORE';
my ($conf, $my_port, $game, $server_only) = (@ARGV, (undef) x 4);
$my_port ||= 7790; $game ||= 7777;
open my $f, '<', $conf or die "$conf is missing\n";
my ($server, $port, $key) = split ' ', scalar <$f>;
my $signature = substr $key, 0, 16;
my $parent = getppid;
my $outside = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '0.0.0.0') or die "network: $@\n";
my $local = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '127.0.0.1', LocalPort => $my_port)
    or die "The bridge is already open in another window.\n";
my @stun = (['stun.l.google.com', 19302], ['stun.cloudflare.com', 3478]);
my $id = pack 'N3', map { int rand 2**32 } 1 .. 3;
my ($tcp, $up, $buffer, $friend, @candidates, %to_game, %last_use, %my_ports) = (undef, 0, '');
my ($heard, $hears_me, $seen, $retry_at, $tE, $tP, $tS, $nstun) = (0) x 8;
my ($public, $home, $status, $started) = ('', '', '', time);

sub linked { time - $heard < 3 && time - $hears_me < 3 }
sub down { close $tcp if $tcp; undef $tcp; $up = 0; $buffer = ''; $retry_at = time + 2 }
sub via_server {
    my $m = shift;
    return unless $up && IO::Select->new($tcp)->can_write(0);
    down() unless defined syswrite $tcp, pack('n', length $m) . $m;
}
sub relay {
    my $m = pack('a1 n', $_[0], $_[1]) . $_[2];
    if (linked()) { send $outside, $signature . $m, 0, $friend } else { via_server($m) }
}
sub handle {
    my $m = shift;
    if ($m =~ /^E(.*)/s) {
        $seen = time;
        @candidates = map { /^(\d+\.\d+\.\d+\.\d+):(\d+)$/ && $2 > 0 && $2 < 65536 ? pack_sockaddr_in($2, inet_aton($1)) : () } split / /, $1;
        return;
    }
    return if length $m < 4;
    my ($kind, $p) = unpack 'a1 n', $m;
    my $d = substr $m, 3;
    send $local, $d, 0, pack_sockaddr_in($p, INADDR_LOOPBACK) if $kind eq 'S' && $my_ports{$p};
    return if $kind ne 'C';
    if (!$to_game{$p}) {
        return if keys %to_game >= 32;
        $to_game{$p} = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '127.0.0.1') or return;
    }
    $last_use{$p} = time;
    send $to_game{$p}, $d, 0, pack_sockaddr_in($game, INADDR_LOOPBACK);
}

while (getppid == $parent) {             # once the game or the window closes, this closes too
    my $now = time;
    if (!$tcp && $now >= $retry_at) {
        $tcp = IO::Socket::INET->new(Proto => 'tcp', PeerAddr => $server, PeerPort => $port, Blocking => 0);
        $retry_at = $now + ($tcp ? 8 : 2);
    }
    if ($tcp && !$up && IO::Select->new($tcp)->can_write(0)) {
        if (!$tcp->sockopt(SO_ERROR) && $tcp->peername) {
            $tcp->blocking(1); setsockopt $tcp, 6, 1, 1;        # TCP_NODELAY
            $up = 1; $tE = $seen = 0;
            down() unless defined syswrite $tcp, $key . 'B';
        } else { down() }
    } elsif ($tcp && !$up && $now >= $retry_at) { down() }
    if (!$server_only && $now >= $tS) {        # asks a STUN server which address I am seen with from outside
        $tS = $now + ($public ? 15 : 1);
        my ($h, $p) = @{ $stun[$nstun++ % 2] };
        if (my $a = inet_aton($h)) {
            send $outside, pack('n n N', 1, 0, 0x2112A442) . $id, 0, pack_sockaddr_in($p, $a);
            my $c = IO::Socket::INET->new(Proto => 'udp', PeerAddr => inet_ntoa($a), PeerPort => $p);
            $home = $c->sockhost . ':' . $outside->sockport if $c;
        }
    }
    if ($up && $now >= $tE) { $tE = $now + 2; via_server("E$public $home") }
    if (!$server_only && $now >= $tP) {
        $tP = $now + .5;
        my $here = $now - $heard < 3;
        send $outside, $signature . 'P' . chr($here ? 1 : 0), 0, $_ for $here ? $friend : @candidates;
    }
    my $next = linked() ? 'Friend connected, direct link.' : $now - $seen < 6 ? 'Friend connected, through the server.'
        : $up ? "Waiting for your friend..." : 'Looking for the bridge: your friend starts it.';
    if ($next ne $status && $now - $started > 3) { $status = $next; print "$status\n" }

    for my $s (IO::Select->new($outside, $local, values %to_game, $up ? $tcp : ())->can_read(.05)) {
        if ($tcp && $s == $tcp) {
            if (!sysread $tcp, $buffer, 65536, length $buffer) { down(); next }
            while (length $buffer >= 2 && length($buffer) - 2 >= (my $k = unpack 'n', $buffer)) {
                my $m = substr $buffer, 2, $k; substr($buffer, 0, 2 + $k) = ''; handle($m);
            }
            next;
        }
        my $src = recv $s, my $b, 65536, 0;
        next unless defined $src;
        if ($s == $local) { my ($p) = unpack_sockaddr_in($src); $my_ports{$p} = 1; relay('C', $p, $b) }
        elsif ($s == $outside) {
            if (length $b >= 32 && substr($b, 0, 2) eq "\1\1" && substr($b, 8, 12) eq $id) {
                for (my $i = 20; $i + 12 <= length $b;) {
                    my ($t, $l) = unpack 'n n', substr $b, $i;
                    if ($t == 0x20) { my ($p, $ip) = unpack 'x2 n N', substr $b, $i + 4; $public = inet_ntoa(pack 'N', $ip ^ 0x2112A442) . ':' . ($p ^ 0x2112) }
                    $i += 4 + ($l + 3 & ~3);
                }
            } elsif (!$server_only && length $b > 17 && substr($b, 0, 16) eq $signature) {
                $friend = $src; $heard = time;
                if (substr($b, 16, 1) eq 'P') { $hears_me = time if ord substr $b, 17, 1 } else { handle(substr $b, 16) }
            }
        } else { my ($p) = grep { $to_game{$_} == $s } keys %to_game; relay('S', $p, $b) if defined $p }
    }
    for (keys %to_game) { delete $to_game{$_} if time - $last_use{$_} > 120 }
}
