module uim.dfiles.ports.usecases.accounts_usecase;

import uim.dfiles.application.dtos.account_dtos;
import uim.dfiles.domain.types.caller;

interface AccountsUseCase
{
    /// Returns the session secret.
    string login(string name, string password, string address);
    /// Without a password; for the desktop user, whom the operating system has already checked.
    string openSession(string name);
    Caller bySession(string secret);
    Caller byToken(string token);
    void logout(Caller caller);
    void changePassword(Caller caller, string current, string replacement);

    UserDto[] users(Caller caller);
    void addUser(Caller caller, NewUser user);
    void changeUser(Caller caller, string name, UserChange change);
    void removeUser(Caller caller, string name);

    TokenDto[] tokens(Caller caller);
    /// Returns the token, which is shown only once.
    string addToken(Caller caller, NewToken token);
    void removeToken(Caller caller, string id);
}
