import * as AuthSession from 'expo-auth-session';
import * as WebBrowser from 'expo-web-browser';
import { Platform } from 'react-native';

// Sign-in in the system browser (RFC 8252), never in an embedded web view:
// expo-auth-session builds the Authorization Code request with PKCE (S256) and
// `state`, opens it with expo-web-browser and checks `state` on the way back.
export interface AuthorizeRequest {
  authorizationEndpoint: string;
  clientId: string;
  redirectUri: string;
  scopes: string[];
  nonce: string;
}

export type AuthorizeResult =
  { type: 'success'; code: string; codeVerifier: string } | { type: 'cancel' } | { type: 'error'; error: string };

export interface AuthBrowser {
  authorize(request: AuthorizeRequest): Promise<AuthorizeResult>;
}

export function createSystemAuthBrowser(): AuthBrowser {
  WebBrowser.maybeCompleteAuthSession();
  return {
    async authorize({ authorizationEndpoint, clientId, redirectUri, scopes, nonce }) {
      const request = new AuthSession.AuthRequest({
        clientId,
        redirectUri,
        scopes,
        responseType: AuthSession.ResponseType.Code,
        usePKCE: true,
        codeChallengeMethod: AuthSession.CodeChallengeMethod.S256,
        // Asks for the credentials at every sign-in: a sign-out is never undone
        // by a session left open in the system browser.
        prompt: AuthSession.Prompt.Login,
        extraParams: { nonce },
      });
      const result = await request.promptAsync(
        { authorizationEndpoint },
        // iOS: no cookie shared with Safari for this sign-in.
        Platform.OS === 'ios' ? { preferEphemeralSession: true } : {},
      );
      if (result.type === 'success') {
        const code = result.params.code;
        if (!code || !request.codeVerifier) return { type: 'error', error: 'missing_code' };
        return { type: 'success', code, codeVerifier: request.codeVerifier };
      }
      if (result.type === 'error') return { type: 'error', error: result.error?.code ?? 'authorization_error' };
      return { type: 'cancel' };
    },
  };
}
