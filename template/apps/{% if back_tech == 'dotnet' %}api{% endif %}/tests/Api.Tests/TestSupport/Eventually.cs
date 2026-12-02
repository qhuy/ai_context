namespace Api.Tests.TestSupport;

/// <summary>Waits for what the back does beside its answer (the request log and the metrics come after it).</summary>
public static class Eventually
{
    /// <summary>Waits until the condition holds, fifteen seconds at most: a loaded machine only makes it longer.</summary>
    public static async Task True(Func<Task<bool>> condition)
    {
        ArgumentNullException.ThrowIfNull(condition);
        for (var i = 0; i < 1500 && !await condition(); i++)
        {
            await Task.Delay(10);
        }

        Assert.True(await condition(), "condition not reached within fifteen seconds");
    }

    /// <summary>Waits until the condition holds.</summary>
    public static Task True(Func<bool> condition) => True(() => Task.FromResult(condition()));
}
