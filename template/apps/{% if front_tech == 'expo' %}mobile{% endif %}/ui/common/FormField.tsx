import { View } from 'react-native';

import { Input } from '@/ui/primitives/input';
import { Label } from '@/ui/primitives/label';
import { Text } from '@/ui/primitives/text';
import { Textarea } from '@/ui/primitives/textarea';

// Labelled text field with its error message, controlled by the caller
// (React Hook Form). The label names the field for screen readers.
export interface FormFieldProps {
  id: string;
  label: string;
  value: string;
  onChangeText: (value: string) => void;
  onBlur?: () => void;
  error?: string;
  multiline?: boolean;
  maxLength?: number;
  editable?: boolean;
}

export function FormField({
  id,
  label,
  value,
  onChangeText,
  onBlur,
  error,
  multiline,
  maxLength,
  editable = true,
}: FormFieldProps) {
  const Field = multiline ? Textarea : Input;
  return (
    <View className="gap-2">
      <Label nativeID={`${id}-label`} htmlFor={id}>
        {label}
      </Label>
      <Field
        id={id}
        nativeID={id}
        testID={id}
        value={value}
        onChangeText={onChangeText}
        onBlur={onBlur}
        maxLength={maxLength}
        editable={editable}
        aria-disabled={editable ? undefined : true}
        aria-labelledby={`${id}-label`}
        accessibilityLabel={label}
        aria-invalid={error ? true : undefined}
        {...(error ? { accessibilityHint: error } : {})}
      />
      {error ? (
        <Text className="text-destructive text-sm" accessibilityLiveRegion="polite" role="alert">
          {error}
        </Text>
      ) : null}
    </View>
  );
}
