import type { Texts } from '@/lib/i18n';

// Texts of the example module, in French and English.
export const notesTexts = {
  fr: {
    title: 'Mes notes',
    new: 'Nouvelle note',
    edit: 'Modifier la note',
    loadError: 'Impossible de charger les notes.',
    loadMore: 'Afficher plus',
    empty: 'Aucune note pour le moment',
    emptyMessage: 'Créez votre première note.',
    delete: 'Supprimer',
    deleted: 'Note supprimée.',
    changedElsewhere: 'Cette note a été modifiée ailleurs. Enregistrer remplace cette version.',
    reload: 'Charger la dernière version',
    open: 'Ouvre la note pour la modifier',
    form: {
      title: 'Titre',
      body: 'Contenu',
      titleRequired: 'Le titre est obligatoire.',
      titleTooLong: 'Le titre dépasse 200 caractères.',
      bodyTooLong: 'Le contenu dépasse 10 000 caractères.',
      saved: 'Note enregistrée.',
    },
  },
  en: {
    title: 'My notes',
    new: 'New note',
    edit: 'Edit note',
    loadError: 'The notes could not be loaded.',
    loadMore: 'Show more',
    empty: 'No notes yet',
    emptyMessage: 'Create your first note.',
    delete: 'Delete',
    deleted: 'Note deleted.',
    changedElsewhere: 'This note was changed elsewhere. Saving replaces that version.',
    reload: 'Load the latest version',
    open: 'Opens the note to edit it',
    form: {
      title: 'Title',
      body: 'Content',
      titleRequired: 'The title is required.',
      titleTooLong: 'The title is longer than 200 characters.',
      bodyTooLong: 'The content is longer than 10,000 characters.',
      saved: 'Note saved.',
    },
  },
} satisfies Texts;
