// Constants de routage et normalisation des rôles utilisateur.
// Ce fichier est importé par LoginPassword.tsx pour le mapping rôle → route.

/**
 * Normalise un nom de rôle utilisateur vers sa clé de routage canonique.
 * Exemple : 'admin_general' → 'admin', 'super_admin' → 'super_admin'
 */
export function normalizeRole(role: string): string {
  const map: Record<string, string> = {
    'admin_general': 'admin',
    'super_admin': 'super_admin',
    'admin_national': 'admin_national',
    'gestionnaire_zone': 'gestionnaire_zone',
    'operateur_terrain': 'operateur_terrain',
    'marchand': 'marchand',
    'producteur': 'producteur',
    'cooperateur': 'cooperateur',
    'identificateur': 'identificateur',
    'institution': 'institution',
  };
  return map[role] || role;
}

/**
 * Mapping rôle → route de redirection après connexion.
 * Les routes back-office sont préfixées par /backoffice/.
 * Les routes acteurs (mobile) sont des chemins simples.
 */
export const ROLE_ROUTES: Record<string, string> = {
  'admin': '/backoffice/dashboard',
  'super_admin': '/backoffice/dashboard',
  'admin_national': '/backoffice/dashboard',
  'gestionnaire_zone': '/backoffice/dashboard',
  'operateur_terrain': '/backoffice/dashboard',
  'marchand': '/marchand',
  'producteur': '/producteur',
  'cooperateur': '/cooperative',
  'identificateur': '/identificateur',
  'institution': '/institution',
};
