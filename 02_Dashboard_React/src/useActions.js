import { useState } from 'react';

// Lance une action sur l'API (création, modification, suppression),
// affiche le message de réussite ou l'erreur renvoyée, puis recharge la page.
export function useActions(recharger) {
  const [erreur, setErreur] = useState(null);
  const [message, setMessage] = useState(null);

  async function agir(action, succes) {
    setErreur(null);
    setMessage(null);
    try {
      await action();
      setMessage(succes);
      recharger();
      return true;
    } catch (e) {
      setErreur(e.message);
      return false;
    }
  }

  return { erreur, setErreur, message, agir };
}

// Convertit la saisie d'un champ en entier positif, ou null si invalide.
export function lireEntier(valeur) {
  const nombre = Number(valeur);
  return valeur !== '' && Number.isInteger(nombre) && nombre >= 0
    ? nombre
    : null;
}
