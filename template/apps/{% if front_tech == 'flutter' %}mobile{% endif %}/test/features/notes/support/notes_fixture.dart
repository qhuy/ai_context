/// Data of the tests of the notes feature: copied and renamed with the
/// feature when a new one is added (README, « Ajouter une feature »).
const noteId = '0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f';

Map<String, Object?> noteJson({
  String id = noteId,
  String title = 'Groceries',
  String body = 'Milk',
}) => {
  'id': id,
  'title': title,
  'body': body,
  'createdAt': '2026-11-01T10:00:00Z',
  'updatedAt': '2026-11-02T10:00:00Z',
};
