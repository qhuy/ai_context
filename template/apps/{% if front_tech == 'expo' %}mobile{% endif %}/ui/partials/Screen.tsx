import type { ReactNode } from 'react';
import { View } from 'react-native';
import { SafeAreaView, type Edge } from 'react-native-safe-area-context';

// Page frame: safe areas, theme background, readable width on tablets and web.
export function Screen({ children, edges = ['bottom', 'left', 'right'] }: { children?: ReactNode; edges?: Edge[] }) {
  return (
    <SafeAreaView edges={edges} className="bg-background flex-1">
      <View className="w-full max-w-2xl flex-1 self-center">{children}</View>
    </SafeAreaView>
  );
}
