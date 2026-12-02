import type { ComponentProps } from 'react';

import { Input } from '@/ui/primitives/input';
import { Label } from '@/ui/primitives/label';
import { Textarea } from '@/ui/primitives/textarea';

// Labelled text field with its error message, registered by the caller (React Hook
// Form: `{...register('title')}`). The label names the field; the message is tied
// to it (aria-describedby) and announced.
export interface FormFieldProps extends Omit<ComponentProps<'input'> & ComponentProps<'textarea'>, 'id'> {
  id: string;
  label: string;
  error?: string;
  multiline?: boolean;
}

export function FormField({ id, label, error, multiline, ...field }: FormFieldProps) {
  const describedBy = error ? `${id}-error` : undefined;
  const shared = { id, 'aria-invalid': error ? true : undefined, 'aria-describedby': describedBy };
  return (
    <div className="flex flex-col gap-2">
      <Label htmlFor={id}>{label}</Label>
      {multiline ? (
        <Textarea {...(field as ComponentProps<'textarea'>)} {...shared} className="min-h-32" />
      ) : (
        <Input {...(field as ComponentProps<'input'>)} {...shared} />
      )}
      {error ? (
        <p id={describedBy} role="alert" className="text-sm text-destructive">
          {error}
        </p>
      ) : null}
    </div>
  );
}
