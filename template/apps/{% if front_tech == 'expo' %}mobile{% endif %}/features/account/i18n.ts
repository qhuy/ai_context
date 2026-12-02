import type { Texts } from '@/lib/i18n';

export const accountTexts = {
  fr: {
    signIn: {
      title: 'Bienvenue',
      message: 'Connectez-vous pour retrouver vos notes.',
      action: 'Se connecter',
      cancelled: 'Connexion annulée.',
      failed: 'La connexion a échoué. Réessayez.',
      purgePending: "Vous êtes déconnecté, mais l'appareil n'a pas pu effacer votre session.",
      purgeRetry: 'Effacer à nouveau',
    },
    profile: {
      title: 'Profil',
      loadError: 'Impossible de charger le profil.',
      subject: 'Identifiant',
      roles: 'Rôles',
      noRole: 'Aucun',
      since: 'Compte créé le {{date}}',
      signOut: 'Se déconnecter',
      signOutFailed: "La déconnexion n'a pas abouti. Réessayez.",
      deleteAccount: 'Supprimer mon compte',
      confirmDelete: 'Confirmer la suppression définitive',
      deleteUnknown:
        "La suppression n'a pas pu être confirmée. Déconnectez-vous ; l'accès à l'application est suspendu d'ici là.",
      deleteWarning: 'Vos notes et votre compte seront supprimés. Cette action est définitive.',
    },
  },
  en: {
    signIn: {
      title: 'Welcome',
      message: 'Sign in to find your notes.',
      action: 'Sign in',
      cancelled: 'Sign-in cancelled.',
      failed: 'Sign-in failed. Try again.',
      purgePending: 'You are signed out, but the device could not erase your session.',
      purgeRetry: 'Erase again',
    },
    profile: {
      title: 'Profile',
      loadError: 'The profile could not be loaded.',
      subject: 'Identifier',
      roles: 'Roles',
      noRole: 'None',
      since: 'Account created on {{date}}',
      signOut: 'Sign out',
      signOutFailed: 'You could not be signed out. Try again.',
      deleteAccount: 'Delete my account',
      confirmDelete: 'Confirm the permanent deletion',
      deleteUnknown: 'The deletion could not be confirmed. Sign out; the app is suspended until then.',
      deleteWarning: 'Your notes and your account will be deleted. This cannot be undone.',
    },
  },
} satisfies Texts;
