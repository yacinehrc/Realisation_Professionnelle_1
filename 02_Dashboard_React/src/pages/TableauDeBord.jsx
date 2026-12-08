import { useEffect, useState } from 'react';
import { getDashboard } from '../api';

export default function TableauDeBord() {
  const [donnees, setDonnees] = useState(null);
  const [erreur, setErreur] = useState(null);

  useEffect(() => {
    getDashboard().then(setDonnees).catch((e) => setErreur(e.message));
  }, []);

  if (erreur) return <p className="erreur">{erreur}</p>;
  if (!donnees) return <p>Chargement…</p>;

  return (
    <section>
      <h1>Tableau de bord</h1>
      <div className="indicateurs">
        <p><strong>{donnees.articles}</strong> articles</p>
        <p><strong>{donnees.pieces}</strong> pièces en stock</p>
        <p><strong>{donnees.ruptures}</strong> ruptures</p>
        <p><strong>{donnees.stocksFaibles}</strong> stocks faibles</p>
      </div>

      <h2>À surveiller</h2>
      {donnees.aSurveiller.length === 0 ? (
        <p>Aucun stock à surveiller.</p>
      ) : (
        <table>
          <thead>
            <tr><th>Article</th><th>Taille</th><th>Quantité</th><th>Seuil</th></tr>
          </thead>
          <tbody>
            {donnees.aSurveiller.map((ligne) => (
              <tr key={ligne.id} className={ligne.quantite === 0 ? 'rupture' : 'faible'}>
                <td>{ligne.article}</td>
                <td>{ligne.taille}</td>
                <td>{ligne.quantite}</td>
                <td>{ligne.seuilAlerte}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  );
}
