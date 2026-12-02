import type { ErrorCode } from '@/lib/api/errors';

// Texts shared by every screen, in French and English (UX-1). A feature keeps
// its own texts in features/<feature>/i18n.ts.
type ErrorTexts = Record<ErrorCode | 'network_error', string>;

const fr = {
  appName: 'Application',
  loading: 'Chargement…',
  retry: 'Réessayer',
  back: 'Retour',
  cancel: 'Annuler',
  save: 'Enregistrer',
  requestId: 'Référence du support : {{id}}',
  notFound: { title: 'Page introuvable', back: "Revenir à l'accueil" },
  errors: {
    bad_request: 'La demande est invalide.',
    invalid_cursor: 'La liste a changé, rechargez-la.',
    unauthenticated: 'Votre session a expiré. Reconnectez-vous.',
    forbidden: "Vous n'avez pas accès à cette ressource.",
    csrf_failed: 'La demande a été refusée par sécurité. Réessayez.',
    not_found: "Cet élément n'existe pas ou plus.",
    method_not_allowed: 'Action impossible.',
    payload_too_large: 'Le contenu est trop long.',
    unsupported_media_type: 'Format refusé.',
    validation_failed: 'Certains champs sont invalides.',
    rate_limited: 'Trop de demandes. Patientez avant de réessayer.',
    internal_error: 'Une erreur est survenue. Réessayez plus tard.',
    unavailable: 'Le service est momentanément indisponible.',
    network_error: 'Connexion impossible. Vérifiez votre réseau.',
  } satisfies ErrorTexts,
};

const en: typeof fr = {
  appName: 'App',
  loading: 'Loading…',
  retry: 'Try again',
  back: 'Back',
  cancel: 'Cancel',
  save: 'Save',
  requestId: 'Support reference: {{id}}',
  notFound: { title: 'Page not found', back: 'Back to home' },
  errors: {
    bad_request: 'The request is not valid.',
    invalid_cursor: 'The list has changed, reload it.',
    unauthenticated: 'Your session has expired. Sign in again.',
    forbidden: 'You do not have access to this resource.',
    csrf_failed: 'The request was refused for security reasons. Try again.',
    not_found: 'This item does not exist any more.',
    method_not_allowed: 'This action is not possible.',
    payload_too_large: 'The content is too long.',
    unsupported_media_type: 'This format is refused.',
    validation_failed: 'Some fields are not valid.',
    rate_limited: 'Too many requests. Wait before trying again.',
    internal_error: 'Something went wrong. Try again later.',
    unavailable: 'The service is unavailable for now.',
    network_error: 'Cannot connect. Check your network.',
  },
};

export const commonTexts = { fr, en };
