import { useEffect, useState } from 'react';
import { Navigate, NavLink, Outlet, Route, Routes, useNavigate } from 'react-router-dom';
import {
  createCategorie,
  createTaille,
  deleteCategorie,
  deleteTaille,
  getCategories,
  getNom,
  getTailles,
  getToken,
  logout,
  updateCategorie,
  updateTaille,
} from './api';
import Articles from './pages/Articles';
import Login from './pages/Login';
import Referentiel from './pages/Referentiel';
import Stocks from './pages/Stocks';
import TableauDeBord from './pages/TableauDeBord';

// Mise en page commune aux pages de gestion : menu en haut, page en dessous.
function Layout({ nom }) {
  return (
    <>
      <header>
        <strong className="marque">Breloque</strong>
        <nav>
          <NavLink to="/" end>Tableau de bord</NavLink>
          <NavLink to="/stocks">Stocks</NavLink>
          <NavLink to="/articles">Articles</NavLink>
          <NavLink to="/categories">Catégories</NavLink>
          <NavLink to="/tailles">Tailles</NavLink>
        </nav>
        <span className="utilisateur">{nom}</span>
        {/* logout() oublie la session même si l'API ne répond pas. */}
        <button className="secondaire" onClick={() => logout().catch(() => {})}>
          Déconnexion
        </button>
      </header>
      <main>
        <Outlet />
      </main>
    </>
  );
}

export default function App() {
  // null = pas connecté ; sinon le nom renvoyé par POST /auth/login.
  const [nom, setNom] = useState(() => (getToken() ? (getNom() ?? '') : null));
  const navigate = useNavigate();
  const connecte = nom !== null;

  // Déconnexion ou jeton expiré (401) : retour à la page de connexion.
  useEffect(() => {
    const finDeSession = () => {
      setNom(null);
      navigate('/login', { replace: true });
    };
    window.addEventListener('session-terminee', finDeSession);
    return () => window.removeEventListener('session-terminee', finDeSession);
  }, [navigate]);

  function connexion(nomUtilisateur) {
    setNom(nomUtilisateur);
    navigate('/', { replace: true });
  }

  return (
    <Routes>
      <Route
        path="/login"
        element={connecte ? <Navigate to="/" replace /> : <Login onConnexion={connexion} />}
      />

      {/* Toutes les pages suivantes demandent d'être connecté. */}
      <Route element={connecte ? <Layout nom={nom} /> : <Navigate to="/login" replace />}>
        <Route index element={<TableauDeBord />} />
        <Route path="stocks" element={<Stocks />} />
        <Route path="articles" element={<Articles />} />
        <Route
          path="categories"
          element={
            <Referentiel
              titre="Catégories"
              nom="Catégorie"
              charger={getCategories}
              creer={createCategorie}
              modifier={updateCategorie}
              supprimer={deleteCategorie}
            />
          }
        />
        <Route
          path="tailles"
          element={
            <Referentiel
              titre="Tailles"
              nom="Taille"
              charger={getTailles}
              creer={createTaille}
              modifier={updateTaille}
              supprimer={deleteTaille}
            />
          }
        />
      </Route>

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
