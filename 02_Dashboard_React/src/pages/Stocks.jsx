import { useEffect, useState } from 'react';
import {
  createStock,
  deleteStock,
  getArticles,
  getStocks,
  getTailles,
  updateStock,
} from '../api';
import { lireEntier, useActions } from '../useActions';

// Une ligne du tableau, avec la quantité et le seuil modifiables.
function LigneStock({ stock, onEnregistrer, onSupprimer }) {
  const [quantite, setQuantite] = useState(String(stock.quantite));
  const [seuil, setSeuil] = useState(String(stock.seuilAlerte));

  let etat = '';
  if (stock.quantite === 0) etat = 'rupture';
  else if (stock.quantite <= stock.seuilAlerte) etat = 'faible';

  return (
    <tr className={etat}>
      <td>{stock.article}</td>
      <td>{stock.taille}</td>
      <td>
        <input
          type="number"
          min="0"
          value={quantite}
          onChange={(e) => setQuantite(e.target.value)}
        />
      </td>
      <td>
        <input
          type="number"
          min="0"
          value={seuil}
          onChange={(e) => setSeuil(e.target.value)}
        />
      </td>
      <td className="actions">
        <button onClick={() => onEnregistrer(stock, quantite, seuil)}>
          Enregistrer
        </button>
        <button className="danger" onClick={() => onSupprimer(stock)}>
          Supprimer
        </button>
      </td>
    </tr>
  );
}

const nouveauStock = { idArticle: '', idTaille: '', quantite: '', seuilAlerte: '5' };

export default function Stocks() {
  const [stocks, setStocks] = useState(null);
  const [articles, setArticles] = useState([]);
  const [tailles, setTailles] = useState([]);
  const [form, setForm] = useState(nouveauStock);
  // Incrémenté après chaque action pour relire les données.
  const [version, setVersion] = useState(0);
  const { erreur, setErreur, message, agir } = useActions(() =>
    setVersion((v) => v + 1),
  );

  useEffect(() => {
    Promise.all([getStocks(), getArticles(), getTailles()])
      .then(([s, a, t]) => {
        setStocks(s);
        setArticles(a);
        setTailles(t);
      })
      .catch((e) => setErreur(e.message));
  }, [version, setErreur]);

  function enregistrer(stock, quantite, seuil) {
    const q = lireEntier(quantite);
    const s = lireEntier(seuil);
    if (q === null || s === null) {
      setErreur('La quantité et le seuil doivent être des entiers positifs.');
      return;
    }
    agir(() => updateStock(stock.id, q, s), `Stock « ${stock.article} ${stock.taille} » modifié.`);
  }

  function supprimer(stock) {
    if (!window.confirm(`Supprimer le stock ${stock.article} en ${stock.taille} ?`)) return;
    agir(() => deleteStock(stock.id), 'Stock supprimé.');
  }

  async function ajouter(event) {
    event.preventDefault();
    const quantite = lireEntier(form.quantite);
    const seuilAlerte = lireEntier(form.seuilAlerte);
    if (quantite === null || seuilAlerte === null) {
      setErreur('La quantité et le seuil doivent être des entiers positifs.');
      return;
    }
    const ok = await agir(
      () =>
        createStock({
          idArticle: Number(form.idArticle),
          idTaille: Number(form.idTaille),
          quantite,
          seuilAlerte,
        }),
      'Stock ajouté.',
    );
    if (ok) setForm(nouveauStock);
  }

  const changer = (champ) => (e) => setForm({ ...form, [champ]: e.target.value });

  if (!stocks) return erreur ? <p className="erreur">{erreur}</p> : <p>Chargement…</p>;

  return (
    <section>
      <h1>Stocks</h1>
      {message && <p className="succes">{message}</p>}
      {erreur && <p className="erreur">{erreur}</p>}

      <table>
        <thead>
          <tr><th>Article</th><th>Taille</th><th>Quantité</th><th>Seuil d'alerte</th><th></th></tr>
        </thead>
        <tbody>
          {stocks.map((stock) => (
            <LigneStock
              // La clé change avec les valeurs : la ligne est réinitialisée après rechargement.
              key={`${stock.id}-${stock.quantite}-${stock.seuilAlerte}`}
              stock={stock}
              onEnregistrer={enregistrer}
              onSupprimer={supprimer}
            />
          ))}
        </tbody>
      </table>

      <h2>Ajouter un stock</h2>
      <form className="formulaire" onSubmit={ajouter}>
        <label>
          Article
          <select value={form.idArticle} onChange={changer('idArticle')} required>
            <option value="">— Choisir —</option>
            {articles.map((a) => (
              <option key={a.id} value={a.id}>{a.nom}</option>
            ))}
          </select>
        </label>
        <label>
          Taille
          <select value={form.idTaille} onChange={changer('idTaille')} required>
            <option value="">— Choisir —</option>
            {tailles.map((t) => (
              <option key={t.id} value={t.id}>{t.libelle}</option>
            ))}
          </select>
        </label>
        <label>
          Quantité
          <input type="number" min="0" value={form.quantite} onChange={changer('quantite')} required />
        </label>
        <label>
          Seuil d'alerte
          <input type="number" min="0" value={form.seuilAlerte} onChange={changer('seuilAlerte')} required />
        </label>
        <button type="submit">Ajouter</button>
      </form>
    </section>
  );
}
