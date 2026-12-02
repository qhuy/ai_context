import { ActivityIndicator, View } from 'react-native';

import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

// The three non-success states of a screen (UX-1). Texts come from the caller,
// already translated: a generic component never reads i18n, a session or the API.
export function LoadingState({ label }: { label: string }) {
  return (
    <View
      className="flex-1 items-center justify-center gap-3 p-6"
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={label}
    >
      <ActivityIndicator accessibilityElementsHidden importantForAccessibility="no" />
      <Text className="text-muted-foreground">{label}</Text>
    </View>
  );
}

export function EmptyState({ title, message, action }: { title: string; message?: string; action?: React.ReactNode }) {
  return (
    <View className="flex-1 items-center justify-center gap-3 p-6">
      <Text variant="h4" role="heading">
        {title}
      </Text>
      {message ? <Text className="text-muted-foreground text-center">{message}</Text> : null}
      {action}
    </View>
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
    <View className="flex-1 items-center justify-center gap-3 p-6">
      <Text className="text-destructive text-center" role="alert">
        {message}
      </Text>
      {detail ? <Text className="text-muted-foreground text-center text-sm">{detail}</Text> : null}
      {onRetry && retryLabel ? (
        <Button variant="outline" onPress={onRetry} accessibilityLabel={retryLabel}>
          <Text>{retryLabel}</Text>
        </Button>
      ) : null}
    </View>
  );
}
