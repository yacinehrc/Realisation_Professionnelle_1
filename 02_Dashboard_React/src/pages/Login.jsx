import { useState } from 'react';
import { login } from '../api';

export default function Login({ onConnexion }) {
  const [identifiant, setIdentifiant] = useState('');
  const [motDePasse, setMotDePasse] = useState('');
  const [erreur, setErreur] = useState(null);

  async function envoyer(event) {
    event.preventDefault();
    try {
      const nom = await login(identifiant, motDePasse);
      onConnexion(nom);
    } catch (e) {
      setErreur(e.message);
    }
  }

  return (
    <form className="login" onSubmit={envoyer}>
      <h1>Breloque — Administration</h1>
      <input
        value={identifiant}
        onChange={(e) => setIdentifiant(e.target.value)}
        placeholder="Identifiant"
        autoComplete="username"
      />
      <input
        type="password"
        value={motDePasse}
        onChange={(e) => setMotDePasse(e.target.value)}
        placeholder="Mot de passe"
        autoComplete="current-password"
      />
      <button type="submit">Se connecter</button>
      {erreur && <p className="erreur">{erreur}</p>}
    </form>
  );
}
