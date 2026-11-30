namespace Api.SharedKernel;

/// <summary>Kind of an expected failure: what the caller did wrong, never an infrastructure failure.</summary>
public enum ErrorKind
{
    /// <summary>Some input fields are invalid (422 validation_failed).</summary>
    Invalid,

    /// <summary>The resource does not exist, or belongs to another user (404 not_found).</summary>
    NotFound,

    /// <summary>The request cannot be read at all; <see cref="Error.Code"/> names the contract code.</summary>
    Malformed,
}

/// <summary>One invalid input field.</summary>
/// <param name="Field">Name of the field ("" for the whole body).</param>
/// <param name="Message">Safe explanation, shown to the caller.</param>
public sealed record FieldError(string Field, string Message);

/// <summary>An expected failure returned by a handler (rule tech-dotnet.md: Result, never throw).</summary>
/// <param name="Kind">Kind of failure.</param>
/// <param name="Code">Contract code of a malformed request (bad_request, invalid_cursor…); empty otherwise.</param>
/// <param name="Fields">Invalid fields, for <see cref="ErrorKind.Invalid"/>.</param>
public sealed record Error(ErrorKind Kind, string Code, IReadOnlyList<FieldError> Fields)
{
    /// <summary>The resource does not exist, or belongs to another user.</summary>
    public static Error NotFound { get; } = new(ErrorKind.NotFound, string.Empty, []);

    /// <summary>Invalid input fields.</summary>
    public static Error Invalid(IReadOnlyList<FieldError> fields) => new(ErrorKind.Invalid, string.Empty, fields);

    /// <summary>A request that cannot be read (code of the contract).</summary>
    public static Error Malformed(string code) => new(ErrorKind.Malformed, code, []);
}

/// <summary>The empty value of a handler that returns nothing.</summary>
public readonly record struct Unit;

/// <summary>Outcome of a handler: a value, or an expected <see cref="SharedKernel.Error"/>.</summary>
/// <typeparam name="T">Type of the value.</typeparam>
public readonly struct Result<T>
{
    private readonly T? value;
    private readonly Error? error;

    private Result(T? value, Error? error)
    {
        this.value = value;
        this.error = error;
    }

    /// <summary>Gets a value indicating whether the handler succeeded.</summary>
    public bool IsSuccess => error is null;

    /// <summary>Gets the value of a success.</summary>
    public T Value => error is null ? value! : throw new InvalidOperationException("no value: the result is a failure");

    /// <summary>Gets the error of a failure.</summary>
    public Error Error => error ?? throw new InvalidOperationException("no error: the result is a success");

    /// <summary>Wraps a value.</summary>
    public static implicit operator Result<T>(T value) => new(value, null);

    /// <summary>Wraps an error.</summary>
    public static implicit operator Result<T>(Error error) => new(default, error ?? throw new ArgumentNullException(nameof(error)));
}
