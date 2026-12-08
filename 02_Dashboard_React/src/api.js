// Adresse de l'API, modifiable avec la variable VITE_API_URL.
const API_URL = import.meta.env.VITE_API_URL ?? 'http://localhost:8080';

export const getToken = () => sessionStorage.getItem('token');
export const getNom = () => sessionStorage.getItem('nom');

// Oublie la session et prévient l'application (retour à la page de connexion).
function oublierSession() {
  sessionStorage.removeItem('token');
  sessionStorage.removeItem('nom');
  window.dispatchEvent(new Event('session-terminee'));
}

async function appel(chemin, options = {}) {
  const token = getToken();
  const response = await fetch(`${API_URL}${chemin}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
  });

  // Session expirée ou absente : on oublie le jeton.
  if (response.status === 401 && token) oublierSession();
  if (!response.ok) {
    const message = (await response.text()).trim();
    throw new Error(message || `Erreur ${response.status}`);
  }

  const type = response.headers.get('Content-Type') ?? '';
  return type.includes('application/json') ? response.json() : response.text();
}

// Envoie un objet en JSON avec la méthode demandée.
const envoyer = (chemin, method, data) =>
  appel(chemin, { method, body: data ? JSON.stringify(data) : undefined });

// Connexion
export async function login(identifiant, motDePasse) {
  const { token, nom } = await envoyer('/auth/login', 'POST', {
    identifiant,
    motDePasse,
  });
  sessionStorage.setItem('token', token);
  sessionStorage.setItem('nom', nom);
  return nom;
}

export async function logout() {
  try {
    await appel('/auth/logout', { method: 'POST' });
  } finally {
    // Même si l'API ne répond pas, la session est oubliée côté navigateur.
    oublierSession();
  }
}

// Tableau de bord et stocks
export const getDashboard = () => appel('/dashboard');
export const getStocks = () => appel('/stocks');
export const createStock = (stock) => envoyer('/stocks', 'POST', stock);
export const updateStock = (id, quantite, seuilAlerte) =>
  envoyer(`/stocks/${id}`, 'PUT', { quantite, seuilAlerte });
export const deleteStock = (id) => envoyer(`/stocks/${id}`, 'DELETE');

// Articles
export const getArticles = (idCategorie) =>
  appel(idCategorie ? `/articles?categorie=${idCategorie}` : '/articles');
export const getArticle = (id) => appel(`/articles/${id}`);
export const createArticle = (article) =>
  envoyer('/articles', 'POST', article);
export const updateArticle = (id, article) =>
  envoyer(`/articles/${id}`, 'PUT', article);
export const deleteArticle = (id) => envoyer(`/articles/${id}`, 'DELETE');

// Catégories
export const getCategories = () => appel('/categories');
export const createCategorie = (libelle) =>
  envoyer('/categories', 'POST', { libelle });
export const updateCategorie = (id, libelle) =>
  envoyer(`/categories/${id}`, 'PUT', { libelle });
export const deleteCategorie = (id) => envoyer(`/categories/${id}`, 'DELETE');

// Tailles
export const getTailles = () => appel('/tailles');
export const createTaille = (libelle) =>
  envoyer('/tailles', 'POST', { libelle });
export const updateTaille = (id, libelle) =>
  envoyer(`/tailles/${id}`, 'PUT', { libelle });
export const deleteTaille = (id) => envoyer(`/tailles/${id}`, 'DELETE');

// Affiche un prix en euros : 49.9 donne « 49,90 € ».
export const formatPrix = (prix) =>
  new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' }).format(
    prix,
  );
