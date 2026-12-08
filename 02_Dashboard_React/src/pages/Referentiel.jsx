import { useEffect, useState } from 'react';
import { useActions } from '../useActions';

// Une ligne avec son libellé modifiable.
function LigneLibelle({ ligne, onRenommer, onSupprimer }) {
  const [libelle, setLibelle] = useState(ligne.libelle);

  return (
    <tr>
      <td>
        <input value={libelle} onChange={(e) => setLibelle(e.target.value)} />
      </td>
      <td className="actions">
        <button
          onClick={() => onRenommer(ligne, libelle)}
          disabled={libelle.trim() === '' || libelle === ligne.libelle}
        >
          Renommer
        </button>
        <button className="danger" onClick={() => onSupprimer(ligne)}>
          Supprimer
        </button>
      </td>
    </tr>
  );
}

// Page commune aux catégories et aux tailles : même contrat d'API.
export default function Referentiel({ titre, nom, charger, creer, modifier, supprimer }) {
  const [lignes, setLignes] = useState(null);
  const [nouveau, setNouveau] = useState('');
  const [version, setVersion] = useState(0);
  const { erreur, setErreur, message, agir } = useActions(() =>
    setVersion((v) => v + 1),
  );

  useEffect(() => {
    charger().then(setLignes).catch((e) => setErreur(e.message));
  }, [charger, version, setErreur]);

  function renommer(ligne, libelle) {
    agir(() => modifier(ligne.id, libelle.trim()), `${nom} renommée.`);
  }

  function retirer(ligne) {
    if (!window.confirm(`Supprimer « ${ligne.libelle} » ?`)) return;
    // Si elle est encore utilisée, l'API répond 409 et le message s'affiche.
    agir(() => supprimer(ligne.id), `${nom} supprimée.`);
  }

  async function ajouter(event) {
    event.preventDefault();
    const ok = await agir(() => creer(nouveau.trim()), `${nom} ajoutée.`);
    if (ok) setNouveau('');
  }

  if (!lignes) return erreur ? <p className="erreur">{erreur}</p> : <p>Chargement…</p>;

  return (
    <section>
      <h1>{titre}</h1>
      {message && <p className="succes">{message}</p>}
      {erreur && <p className="erreur">{erreur}</p>}

      <table className="etroit">
        <thead>
          <tr><th>Libellé</th><th></th></tr>
        </thead>
        <tbody>
          {lignes.map((ligne) => (
            <LigneLibelle
              key={`${ligne.id}-${ligne.libelle}`}
              ligne={ligne}
              onRenommer={renommer}
              onSupprimer={retirer}
            />
          ))}
        </tbody>
      </table>

      <h2>Ajouter</h2>
      <form className="formulaire" onSubmit={ajouter}>
        <label>
          Libellé
          <input value={nouveau} onChange={(e) => setNouveau(e.target.value)} required />
        </label>
        <button type="submit" disabled={nouveau.trim() === ''}>Ajouter</button>
      </form>
    </section>
  );
}
