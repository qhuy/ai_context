import ArrowLeft from 'lucide-react-native/icons/arrow-left';

import { Button } from '@/ui/primitives/button';
import { Icon } from '@/ui/primitives/icon';

// Back button of a screen header: 44 × 44, named, unlike the one of the navigator.
export function BackButton({ label, onPress }: { label: string; onPress: () => void }) {
  return (
    <Button variant="ghost" size="icon" accessibilityRole="button" accessibilityLabel={label} onPress={onPress}>
      <Icon as={ArrowLeft} className="size-5" />
    </Button>
  );
}
