using Api.SharedKernel;

namespace Api.Modules.Users.Domains;

/// <summary>
/// An account (AUT-4): registered at the first valid request of its owner,
/// identified by the issuer and subject of the token, deleted with all its
/// data on request. No password (D4), no personal data beyond this key (PRV-1).
/// </summary>
internal sealed class User
{
    private User(Guid id, AccountKey key, DateTime createdAt)
    {
        Id = id;
        Key = key;
        CreatedAt = createdAt;
    }

    /// <summary>Gets the id of the account.</summary>
    public Guid Id { get; }

    /// <summary>Gets the identity key.</summary>
    public AccountKey Key { get; }

    /// <summary>Gets the creation time (UTC).</summary>
    public DateTime CreatedAt { get; }

    /// <summary>Restores an account read from the store.</summary>
    public static User Restore(Guid id, AccountKey key, DateTime createdAt) => new(id, key, DateTime.SpecifyKind(createdAt, DateTimeKind.Utc));
}

/// <summary>The identity key of an account: the issuer and the subject of the token, never the subject alone.</summary>
internal sealed record AccountKey
{
    private AccountKey(string issuer, string subject)
    {
        Issuer = issuer;
        Subject = subject;
    }

    /// <summary>Gets the issuer.</summary>
    public string Issuer { get; }

    /// <summary>Gets the subject.</summary>
    public string Subject { get; }

    /// <summary>The key of an issuer and a subject, both required.</summary>
    public static Result<AccountKey> Create(string? issuer, string? subject) =>
        string.IsNullOrEmpty(issuer) || string.IsNullOrEmpty(subject)
            ? Error.Invalid([new FieldError(string.Empty, "issuer and subject are required")])
            : new AccountKey(issuer, subject);
}
