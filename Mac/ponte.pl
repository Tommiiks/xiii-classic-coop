#!/usr/bin/perl
# Come Windows/Ponte.ps1, per il Mac: il gioco parla con 127.0.0.1:7790, qui si porta tutto all'altro PC.
# Uso: ponte.pl ponte.txt [porta locale] [porta del gioco] [solovps]
use strict; use warnings;
use Socket; use IO::Select; use IO::Socket::INET; use Time::HiRes 'time';
$| = 1; $SIG{PIPE} = 'IGNORE';
my ($conf, $mia, $gioco, $solo) = (@ARGV, (undef) x 4);
$mia ||= 7790; $gioco ||= 7777;
open my $f, '<', $conf or die "manca $conf\n";
my ($vps, $porta, $chiave) = split ' ', scalar <$f>;
my $firma = substr $chiave, 0, 16;
my $padre = getppid;
my $fuori = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '0.0.0.0') or die "rete: $@\n";
my $locale = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '127.0.0.1', LocalPort => $mia)
    or die "Il ponte e' gia' aperto in un'altra finestra.\n";
my @stun = (['stun.l.google.com', 19302], ['stun.cloudflare.com', 3478]);
my $id = pack 'N3', map { int rand 2**32 } 1 .. 3;
my ($tcp, $su, $coda, $amico, @forse, %verso, %uso, %mie) = (undef, 0, '');
my ($sentito, $misente, $visto, $riprova, $tE, $tP, $tS, $nstun) = (0) x 8;
my ($pubblico, $casa, $stato, $inizio) = ('', '', '', time);

sub vicini { time - $sentito < 3 && time - $misente < 3 }
sub giu { close $tcp if $tcp; undef $tcp; $su = 0; $coda = ''; $riprova = time + 2 }
sub dalla_vps {
    my $m = shift;
    return unless $su && IO::Select->new($tcp)->can_write(0);
    giu() unless defined syswrite $tcp, pack('n', length $m) . $m;
}
sub manda {
    my $m = pack('a1 n', $_[0], $_[1]) . $_[2];
    if (vicini()) { send $fuori, $firma . $m, 0, $amico } else { dalla_vps($m) }
}
sub arriva {
    my $m = shift;
    if ($m =~ /^E(.*)/s) {
        $visto = time;
        @forse = map { /^(\d+\.\d+\.\d+\.\d+):(\d+)$/ && $2 > 0 && $2 < 65536 ? pack_sockaddr_in($2, inet_aton($1)) : () } split / /, $1;
        return;
    }
    return if length $m < 4;
    my ($tipo, $p) = unpack 'a1 n', $m;
    my $d = substr $m, 3;
    send $locale, $d, 0, pack_sockaddr_in($p, INADDR_LOOPBACK) if $tipo eq 'S' && $mie{$p};
    return if $tipo ne 'C';
    if (!$verso{$p}) {
        return if keys %verso >= 32;
        $verso{$p} = IO::Socket::INET->new(Proto => 'udp', LocalAddr => '127.0.0.1') or return;
    }
    $uso{$p} = time;
    send $verso{$p}, $d, 0, pack_sockaddr_in($gioco, INADDR_LOOPBACK);
}

while (getppid == $padre) {             # chiuso il gioco o la finestra, si chiude anche questo
    my $ora = time;
    if (!$tcp && $ora >= $riprova) {
        $tcp = IO::Socket::INET->new(Proto => 'tcp', PeerAddr => $vps, PeerPort => $porta, Blocking => 0);
        $riprova = $ora + ($tcp ? 8 : 2);
    }
    if ($tcp && !$su && IO::Select->new($tcp)->can_write(0)) {
        if (!$tcp->sockopt(SO_ERROR) && $tcp->peername) {
            $tcp->blocking(1); setsockopt $tcp, 6, 1, 1;        # TCP_NODELAY
            $su = 1; $tE = $visto = 0;
            giu() unless defined syswrite $tcp, $chiave . 'B';
        } else { giu() }
    } elsif ($tcp && !$su && $ora >= $riprova) { giu() }
    if (!$solo && $ora >= $tS) {        # chiede a un server STUN con che indirizzo mi vedono da fuori
        $tS = $ora + ($pubblico ? 15 : 1);
        my ($h, $p) = @{ $stun[$nstun++ % 2] };
        if (my $a = inet_aton($h)) {
            send $fuori, pack('n n N', 1, 0, 0x2112A442) . $id, 0, pack_sockaddr_in($p, $a);
            my $c = IO::Socket::INET->new(Proto => 'udp', PeerAddr => inet_ntoa($a), PeerPort => $p);
            $casa = $c->sockhost . ':' . $fuori->sockport if $c;
        }
    }
    if ($su && $ora >= $tE) { $tE = $ora + 2; dalla_vps("E$pubblico $casa") }
    if (!$solo && $ora >= $tP) {
        $tP = $ora + .5;
        my $qui = $ora - $sentito < 3;
        send $fuori, $firma . 'P' . chr($qui ? 1 : 0), 0, $_ for $qui ? $amico : @forse;
    }
    my $nuovo = vicini() ? 'Amico collegato, linea diretta.' : $ora - $visto < 6 ? 'Amico collegato, si passa dalla VPS.'
        : $su ? "Aspetto l'amico..." : 'Cerco il ponte: lo accende il tuo amico.';
    if ($nuovo ne $stato && $ora - $inizio > 3) { $stato = $nuovo; print "$stato\n" }

    for my $s (IO::Select->new($fuori, $locale, values %verso, $su ? $tcp : ())->can_read(.05)) {
        if ($tcp && $s == $tcp) {
            if (!sysread $tcp, $coda, 65536, length $coda) { giu(); next }
            while (length $coda >= 2 && length($coda) - 2 >= (my $k = unpack 'n', $coda)) {
                my $m = substr $coda, 2, $k; substr($coda, 0, 2 + $k) = ''; arriva($m);
            }
            next;
        }
        my $da = recv $s, my $b, 65536, 0;
        next unless defined $da;
        if ($s == $locale) { my ($p) = unpack_sockaddr_in($da); $mie{$p} = 1; manda('C', $p, $b) }
        elsif ($s == $fuori) {
            if (length $b >= 32 && substr($b, 0, 2) eq "\1\1" && substr($b, 8, 12) eq $id) {
                for (my $i = 20; $i + 12 <= length $b;) {
                    my ($t, $l) = unpack 'n n', substr $b, $i;
                    if ($t == 0x20) { my ($p, $ip) = unpack 'x2 n N', substr $b, $i + 4; $pubblico = inet_ntoa(pack 'N', $ip ^ 0x2112A442) . ':' . ($p ^ 0x2112) }
                    $i += 4 + ($l + 3 & ~3);
                }
            } elsif (!$solo && length $b > 17 && substr($b, 0, 16) eq $firma) {
                $amico = $da; $sentito = time;
                if (substr($b, 16, 1) eq 'P') { $misente = time if ord substr $b, 17, 1 } else { arriva(substr $b, 16) }
            }
        } else { my ($p) = grep { $verso{$_} == $s } keys %verso; manda('S', $p, $b) if defined $p }
    }
    for (keys %verso) { delete $verso{$_} if time - $uso{$_} > 120 }
}
