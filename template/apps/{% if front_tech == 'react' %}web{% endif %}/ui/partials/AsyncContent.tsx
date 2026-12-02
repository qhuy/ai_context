import type { ReactNode } from 'react';

import { EmptyState, ErrorState, LoadingState } from '@/ui/common/StateView';

// The four states of a screen fed by a request (UX-1): loading, error, empty,
// then the content. Texts come from the caller, already translated.
export interface AsyncContentProps {
  status: 'pending' | 'error' | 'success';
  isEmpty?: boolean;
  texts: {
    loading: string;
    error?: string;
    errorDetail?: string;
    retry: string;
    empty?: string;
    emptyMessage?: string;
  };
  onRetry?: () => void;
  emptyAction?: ReactNode;
  children: ReactNode;
}

export function AsyncContent({ status, isEmpty, texts, onRetry, emptyAction, children }: AsyncContentProps) {
  if (status === 'pending') return <LoadingState label={texts.loading} />;
  if (status === 'error') {
    return (
      <ErrorState
        message={texts.error ?? ''}
        {...(texts.errorDetail ? { detail: texts.errorDetail } : {})}
        retryLabel={texts.retry}
        {...(onRetry ? { onRetry } : {})}
      />
    );
  }
  if (isEmpty) {
    return (
      <EmptyState
        title={texts.empty ?? ''}
        {...(texts.emptyMessage ? { message: texts.emptyMessage } : {})}
        action={emptyAction}
      />
    );
  }
  return <>{children}</>;
}
