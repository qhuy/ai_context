using Api.Modules.Users.Applications.Ports;
using Api.Modules.Users.Domains;
using Api.SharedKernel;

namespace Api.Modules.Users.Applications.UseCases;

/// <summary>Registers the caller at its first valid request, or finds its account.</summary>
/// <param name="Issuer">Issuer of the token.</param>
/// <param name="Subject">Subject of the token.</param>
internal sealed record RegisterUserUseCaseCommand(string Issuer, string Subject);

/// <summary>The account of the caller.</summary>
/// <param name="User">The account.</param>
internal sealed record RegisterUserUseCaseResult(User User);

/// <summary>Handles <see cref="RegisterUserUseCaseCommand"/>: the key is the pair issuer and subject.</summary>
internal sealed class RegisterUserUseCaseHandler(IUserStore store)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<RegisterUserUseCaseResult>> HandleAsync(RegisterUserUseCaseCommand command, CancellationToken cancellationToken)
    {
        var key = AccountKey.Create(command.Issuer, command.Subject);
        if (!key.IsSuccess)
        {
            return key.Error;
        }

        return new RegisterUserUseCaseResult(await store.RegisterAsync(key.Value, cancellationToken).ConfigureAwait(false));
    }
}
