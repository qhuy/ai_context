using Api.Modules.Users.Domains;

namespace Api.Modules.Users.Applications.Ports;

/// <summary>Storage of accounts; Infrastructures/PostgresUserStore implements it.</summary>
internal interface IUserStore
{
    /// <summary>The account of <paramref name="key"/>, created if missing (two first requests share one account).</summary>
    Task<User> RegisterAsync(AccountKey key, CancellationToken cancellationToken);

    /// <summary>Removes the account and all its data; a missing account is not an error.</summary>
    Task DeleteAsync(AccountKey key, CancellationToken cancellationToken);
}
