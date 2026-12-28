import { requireNativeView } from 'expo';
import type { ComponentType, Ref } from 'react';
import type { ViewProps } from 'react-native';

export type Evenement = { type: 'moteur' | 'charge' | 'echec' | 'erreur' | 'message'; donnees: string };
export type P12WebRef = { executer(js: string): Promise<string | null>; recharger(): Promise<void>; capturer(largeur: number): Promise<string | null> };
export type P12WebProps = ViewProps & { ref?: Ref<P12WebRef>; reglage: { adresse: string; script: string; agent: string; moteur?: string }; onEvenement?: (e: { nativeEvent: Evenement }) => void };

export const P12Web: ComponentType<P12WebProps> = requireNativeView('P12Web');
