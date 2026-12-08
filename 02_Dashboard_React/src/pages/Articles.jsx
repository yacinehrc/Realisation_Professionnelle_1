import { useEffect, useState } from 'react';
import {
  createArticle,
  deleteArticle,
  formatPrix,
  getArticles,
  getCategories,
  updateArticle,
} from '../api';
import { useActions } from '../useActions';

const articleVide = { nom: '', description: '', prix: '', image: '', idCategorie: '' };

export default function Articles() {
  const [articles, setArticles] = useState(null);
  const [categories, setCategories] = useState([]);
  const [filtre, setFiltre] = useState('');
  const [form, setForm] = useState(articleVide);
  // Identifiant de l'article en cours de modification, ou null pour une création.
  const [enCours, setEnCours] = useState(null);
  const [version, setVersion] = useState(0);
  const { erreur, setErreur, message, agir } = useActions(() =>
    setVersion((v) => v + 1),
  );

  useEffect(() => {
    Promise.all([getArticles(filtre), getCategories()])
      .then(([a, c]) => {
        setArticles(a);
        setCategories(c);
      })
      .catch((e) => setErreur(e.message));
  }, [filtre, version, setErreur]);

  function modifier(article) {
    setEnCours(article.id);
    setForm({
      nom: article.nom,
      description: article.description ?? '',
      prix: String(article.prix),
      image: article.image ?? '',
      idCategorie: String(article.idCategorie),
    });
  }

  function annuler() {
    setEnCours(null);
    setForm(articleVide);
  }

  function supprimer(article) {
    if (!window.confirm(`Supprimer « ${article.nom} » et tous ses stocks ?`)) return;
    agir(() => deleteArticle(article.id), 'Article supprimé.');
    if (enCours === article.id) annuler();
  }

  async function enregistrer(event) {
    event.preventDefault();
    // Accepte « 34,90 » comme « 34.90 ».
    const prix = Number(form.prix.replace(',', '.'));
    if (form.prix === '' || Number.isNaN(prix) || prix < 0) {
      setErreur('Le prix doit être un nombre positif.');
      return;
    }
    // Un PUT remplace tout l'article : on envoie tous les champs.
    const article = {
      nom: form.nom,
      description: form.description,
      prix,
      image: form.image,
      idCategorie: Number(form.idCategorie),
    };
    const ok = await agir(
      () => (enCours ? updateArticle(enCours, article) : createArticle(article)),
      enCours ? 'Article modifié.' : 'Article créé.',
    );
    if (ok) annuler();
  }

  const changer = (champ) => (e) => setForm({ ...form, [champ]: e.target.value });

  if (!articles) return erreur ? <p className="erreur">{erreur}</p> : <p>Chargement…</p>;

  return (
    <section>
      <h1>Articles</h1>
      {message && <p className="succes">{message}</p>}
      {erreur && <p className="erreur">{erreur}</p>}

      <label className="filtre">
        Catégorie :{' '}
        <select value={filtre} onChange={(e) => setFiltre(e.target.value)}>
          <option value="">Toutes</option>
          {categories.map((c) => (
            <option key={c.id} value={c.id}>{c.libelle}</option>
          ))}
        </select>
      </label>

      <table>
        <thead>
          <tr><th>Nom</th><th>Catégorie</th><th>Prix</th><th>Description</th><th></th></tr>
        </thead>
        <tbody>
          {articles.map((article) => (
            <tr key={article.id} className={enCours === article.id ? 'selection' : ''}>
              <td>{article.nom}</td>
              <td>{article.categorie}</td>
              <td>{formatPrix(article.prix)}</td>
              <td>{article.description}</td>
              <td className="actions">
                <button onClick={() => modifier(article)}>Modifier</button>
                <button className="danger" onClick={() => supprimer(article)}>Supprimer</button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      <h2>{enCours ? 'Modifier l\'article' : 'Ajouter un article'}</h2>
      <form className="formulaire" onSubmit={enregistrer}>
        <label>
          Nom
          <input value={form.nom} onChange={changer('nom')} required />
        </label>
        <label>
          Catégorie
          <select value={form.idCategorie} onChange={changer('idCategorie')} required>
            <option value="">— Choisir —</option>
            {categories.map((c) => (
              <option key={c.id} value={c.id}>{c.libelle}</option>
            ))}
          </select>
        </label>
        <label>
          Prix (€)
          <input value={form.prix} onChange={changer('prix')} inputMode="decimal" required />
        </label>
        <label className="large">
          Description
          <input value={form.description} onChange={changer('description')} />
        </label>
        <label className="large">
          Photo (adresse)
          <input value={form.image} onChange={changer('image')} placeholder="/images/sweat.jpg" />
        </label>
        <button type="submit">{enCours ? 'Enregistrer' : 'Ajouter'}</button>
        {enCours && (
          <button type="button" className="secondaire" onClick={annuler}>Annuler</button>
        )}
      </form>
    </section>
  );
}
