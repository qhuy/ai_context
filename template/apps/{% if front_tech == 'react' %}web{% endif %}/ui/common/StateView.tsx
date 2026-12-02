import type { ReactNode } from 'react';

import { Alert, AlertDescription, AlertTitle } from '@/ui/primitives/alert';
import { Button } from '@/ui/primitives/button';
import { Skeleton } from '@/ui/primitives/skeleton';

// The three non-success states of a screen (UX-1). Texts come from the caller,
// already translated: a generic component never reads i18n, a session or the API.
export function LoadingState({ label }: { label: string }) {
  return (
    <div role="status" aria-live="polite" aria-busy="true" className="flex flex-col gap-3 p-6">
      <span className="text-muted-foreground">{label}</span>
      <Skeleton className="h-11 w-full" />
      <Skeleton className="h-11 w-2/3" />
    </div>
  );
}

export function EmptyState({ title, message, action }: { title: string; message?: string; action?: ReactNode }) {
  return (
    <div className="flex flex-col items-center gap-3 p-6 text-center">
      <h2 className="font-heading text-lg font-medium">{title}</h2>
      {message ? <p className="text-muted-foreground">{message}</p> : null}
      {action}
    </div>
  );
}

export interface ErrorStateProps {
  message: string;
  detail?: string;
  retryLabel?: string;
  onRetry?: () => void;
}

export function ErrorState({ message, detail, retryLabel, onRetry }: ErrorStateProps) {
  return (
    <div className="flex flex-col items-start gap-3 p-6">
      <Alert variant="destructive">
        <AlertTitle>{message}</AlertTitle>
        {detail ? <AlertDescription>{detail}</AlertDescription> : null}
      </Alert>
      {onRetry && retryLabel ? (
        <Button variant="outline" onClick={onRetry}>
          {retryLabel}
        </Button>
      ) : null}
    </div>
  );
}
