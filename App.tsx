// Écran de départ : il ne sert qu'à aller chercher les vrais écrans sur le PC de la maison (expo-updates).
// Les modules natifs sont importés ici pour être compilés dans l'appli ; les écrans reçus ensuite s'en servent.
import '@react-native-async-storage/async-storage';
import 'expo-image';
import 'expo-linear-gradient';
import 'expo-video';
import './modules/p12-web';
import * as Updates from 'expo-updates';
import { useEffect, useState } from 'react';
import { ActivityIndicator, Text, View } from 'react-native';

export default function App() {
  const [message, setMessage] = useState('Connexion à ton PC…');
  useEffect(() => {
    let vivant = true;
    (async () => {
      while (vivant) {
        try {
          const r = await Updates.checkForUpdateAsync();
          if (r.isAvailable) {
            setMessage('Installation des écrans…');
            await Updates.fetchUpdateAsync();
            await Updates.reloadAsync();
            return;
          }
          setMessage('Aucun écran publié par le PC pour l’instant.');
        } catch (e) {
          setMessage('Le PC ne répond pas encore. Nouvel essai dans quelques secondes.\n\n' + String((e as Error).message).slice(0, 200));
        }
        await new Promise((ok) => setTimeout(ok, 5000));
      }
    })();
    return () => { vivant = false; };
  }, []);
  return (
    <View style={{ flex: 1, backgroundColor: '#050507', alignItems: 'center', justifyContent: 'center', padding: 160 }}>
      <Text style={{ color: '#fff', fontSize: 80, fontWeight: '800', marginBottom: 60 }}>P12Stream</Text>
      <ActivityIndicator size="large" color="#fff" />
      <Text style={{ color: 'rgba(255,255,255,0.7)', fontSize: 30, lineHeight: 44, textAlign: 'center', marginTop: 60 }}>{message}</Text>
    </View>
  );
}
