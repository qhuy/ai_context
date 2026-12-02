namespace Api.Tests.Application;

public sealed class PerfReferenceTests
{
    [Theory]
    [InlineData(1.2, true)]
    [InlineData(1.21, false)]
    [InlineData(0.5, true)]
    public void BeyondTwentyPercentIsADegradation(double value, bool accepted)
    {
        var error = PerfReference.Against("measure", value, 1, PerfReference.Load().Tolerance);
        Assert.Equal(accepted, error is null);
        Assert.True(accepted || error!.Contains("above the reference", StringComparison.Ordinal));
    }

    [Theory]
    [InlineData("arm64")]
    [InlineData("amd64")]
    public void EveryArchitectureHasTheReferencesThatDoNotDependOnTheHost(string arch)
    {
        var reference = PerfReference.Load().Arch[arch];
        Assert.True(reference.ImageBytes > 0 && reference.GcCommittedBytes > 0);
    }
}
