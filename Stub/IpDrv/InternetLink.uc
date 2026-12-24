// STUB of IpDrv.InternetLink: only what Coop uses. In the game the real package is loaded.
class InternetLink extends InternetInfo;

struct IpAddr
{
    var int Addr;
    var int Port;
};

function GetLocalIP(out IpAddr Arg);
function string IpAddrToString(IpAddr Arg);
