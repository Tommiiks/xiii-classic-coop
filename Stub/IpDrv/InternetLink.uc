// STUB di IpDrv.InternetLink: solo cio' che Coop usa. Nel gioco viene caricato il pacchetto vero.
class InternetLink extends InternetInfo;

struct IpAddr
{
    var int Addr;
    var int Port;
};

function GetLocalIP(out IpAddr Arg);
function string IpAddrToString(IpAddr Arg);
