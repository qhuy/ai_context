import { SignInView } from '@/features/account/components/SignInView';
import { Screen } from '@/ui/partials/Screen';

export default function SignInRoute() {
  return (
    <Screen edges={['top', 'bottom', 'left', 'right']}>
      <SignInView />
    </Screen>
  );
}
