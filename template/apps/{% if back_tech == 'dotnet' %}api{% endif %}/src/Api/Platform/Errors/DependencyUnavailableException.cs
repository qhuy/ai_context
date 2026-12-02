namespace Api.Platform.Errors;

/// <summary>A dependency (the identity provider) cannot be reached: answered 503 unavailable, never with its detail.</summary>
public sealed class DependencyUnavailableException : Exception
{
    /// <summary>Initializes a new instance of the <see cref="DependencyUnavailableException"/> class.</summary>
    public DependencyUnavailableException()
    {
    }

    /// <summary>Initializes a new instance of the <see cref="DependencyUnavailableException"/> class.</summary>
    public DependencyUnavailableException(string message)
        : base(message)
    {
    }

    /// <summary>Initializes a new instance of the <see cref="DependencyUnavailableException"/> class.</summary>
    public DependencyUnavailableException(string message, Exception innerException)
        : base(message, innerException)
    {
    }
}
