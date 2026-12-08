class ApiDocumentation {
  static const String htmlContent = '''
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <title>API Breloque - Textile & Style</title>
  <style>
    body { font-family: Arial, sans-serif; line-height: 1.6; padding: 2em; color: #333; }
    code, pre { background: #f6f8fa; padding: .4em; border-radius: 6px; }
    .endpoint { border-left: 4px solid #8a5a44; padding-left: 1.5em; margin-bottom: 1.5em; }
    .method { font-weight: bold; color: #8a5a44; }
  </style>
</head>
<body>
  <h1>API Breloque - Textile &amp; Style</h1>
  <p>API du tableau de bord de gestion des stocks et du catalogue.</p>

  <h2>Connexion</h2>
  <div class="endpoint">
    <h3><span class="method">POST</span> /auth/login</h3>
    <pre><code>{"identifiant":"...","motDePasse":"..."}</code></pre>
    <p>Renvoie un jeton à envoyer ensuite dans l'en-tête
    <code>Authorization: Bearer &lt;jeton&gt;</code>.</p>
  </div>
  <div class="endpoint">
    <h3><span class="method">POST</span> /auth/logout</h3>
  </div>

  <h2>Tableau de bord (connexion requise)</h2>
  <div class="endpoint">
    <h3><span class="method">GET</span> /dashboard</h3>
    <p>Articles, pièces en stock, ruptures et stocks faibles.</p>
  </div>
  <div class="endpoint">
    <h3><span class="method">GET, POST, PUT, DELETE</span> /stocks</h3>
    <pre><code>{"idArticle":1,"idTaille":5,"quantite":8,"seuilAlerte":3}</code></pre>
  </div>
  <div class="endpoint">
    <h3><span class="method">POST, PUT, DELETE</span> /articles</h3>
    <pre><code>{"nom":"Polo Piqué","prix":34.9,"idCategorie":1}</code></pre>
  </div>
  <div class="endpoint">
    <h3><span class="method">POST, PUT, DELETE</span> /categories et /tailles</h3>
    <pre><code>{"libelle":"Chemise"}</code></pre>
  </div>

  <h2>Catalogue (public)</h2>
  <div class="endpoint">
    <h3><span class="method">GET</span> /articles et /articles/&lt;id&gt;</h3>
    <p>Liste filtrable par catégorie et fiche avec les tailles disponibles.</p>
  </div>
  <div class="endpoint">
    <h3><span class="method">GET</span> /categories et /tailles</h3>
  </div>
</body>
</html>
''';
}
