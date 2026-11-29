import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

// Class name helper of react-native-reusables: merges NativeWind classes.
export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}
