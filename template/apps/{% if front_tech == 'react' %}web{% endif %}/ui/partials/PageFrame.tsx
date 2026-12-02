import type { ReactNode } from 'react';

// Frame of every page: a banner (name of the app, actions) and the main content,
// as landmarks, on a width that stays readable from a phone to a desktop.
export interface PageFrameProps {
  brand: ReactNode;
  actions?: ReactNode;
  children: ReactNode;
}

export function PageFrame({ brand, actions, children }: PageFrameProps) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-3xl flex-col">
      <header className="flex flex-wrap items-center justify-between gap-2 border-b border-border px-4 py-2">
        <div className="font-heading text-lg font-medium">{brand}</div>
        {actions ? <nav className="flex flex-wrap items-center gap-2">{actions}</nav> : null}
      </header>
      <main className="flex flex-1 flex-col">{children}</main>
    </div>
  );
}
