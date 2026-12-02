using System.Net;
using System.Net.Sockets;

namespace Api.Tests.TestSupport;

/// <summary>
/// Free TCP ports of this machine, below the range the system lends to outgoing
/// connections: between this answer and the start of the server, no connection
/// of another test can take the port.
/// </summary>
public static class Ports
{
    private const int First = 20000;
    private const int Count = 12000;
    private static int next = Environment.ProcessId * 97 % Count;

    /// <summary>A port nobody listens on right now, never given twice in a row.</summary>
    public static int Free()
    {
        for (var tries = 0; tries < Count; tries++)
        {
            var port = First + ((Interlocked.Increment(ref next) & int.MaxValue) % Count);
            try
            {
                foreach (var address in new[] { IPAddress.Any, IPAddress.Loopback })
                {
                    using var listener = new TcpListener(address, port);
                    listener.Start();
                }

                return port;
            }
            catch (SocketException)
            {
                // Taken: the next one.
            }
        }

        throw new InvalidOperationException("no free port on this machine");
    }
}
