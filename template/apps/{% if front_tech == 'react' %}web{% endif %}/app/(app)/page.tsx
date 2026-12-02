// example:begin
import { NoteList } from '@/features/notes/components/NoteList';
// example:end

// Home of the signed-in zone. `make remove-example` keeps this route: the first
// feature of the project takes the place of the notes.
export default function HomePage() {
  return (
    <>
      {/* example:begin */}
      <NoteList editHref="/notes/edit/" newHref="/notes/new/" />
      {/* example:end */}
    </>
  );
}
