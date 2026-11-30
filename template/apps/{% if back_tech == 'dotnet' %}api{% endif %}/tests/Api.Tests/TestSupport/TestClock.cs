namespace Api.Tests.TestSupport;

/// <summary>
/// A clock the test moves: it follows the real time, plus the offset added by
/// <see cref="Advance"/>; frozen, it only moves by it (a loaded machine changes nothing).
/// </summary>
public sealed class TestClock(bool frozen = false) : TimeProvider
{
    private readonly DateTimeOffset start = DateTimeOffset.UtcNow;
    private long offsetTicks;

    /// <summary>Moves the clock forward.</summary>
    public void Advance(TimeSpan by) => Interlocked.Add(ref offsetTicks, by.Ticks);

    /// <inheritdoc/>
    public override DateTimeOffset GetUtcNow() => (frozen ? start : base.GetUtcNow()) + TimeSpan.FromTicks(Interlocked.Read(ref offsetTicks));
}
