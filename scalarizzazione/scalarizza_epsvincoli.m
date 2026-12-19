function M = scalarizza_epsvincoli(S, h, soglie, rho)
% SCALARIZZA_EPSVINCOLI  MILP del metodo degli epsilon-vincoli.
%
%   M = scalarizza_epsvincoli(S, h, soglie, rho)
%
%   S        parte comune (base_scalare.m)
%   h        indice dell'obiettivo da minimizzare (1, ..., 7)
%   soglie   vettore 1 x 7 di soglie eps_i sugli obiettivi NORMALIZZATI
%            (0 = vettore ideale, 1 = vettore anti-ideale); la componente h non
%            viene usata, Inf (o NaN) significa "nessun vincolo"
%   rho      (facoltativo, predefinito 0) coefficiente di un termine
%            aggiuntivo, vedi sotto
%
%   E' il problema (eq. "eps_constraint" della tesi) scritto sugli
%   obiettivi normalizzati:
%
%       min   fn_h(x)
%       s.t.  fn_i(x) <= eps_i        i = 1, ..., 7,   i ~= h
%             x in X.
%
%   In unita' naturali la soglia e'  zid_i + eps_i (antiId_i - zid_i).
%   Per il Teorema "epsilon" della tesi ogni soluzione ottima e' un ottimo
%   DEBOLE di Pareto; soglie troppo restrittive rendono il problema
%   inammissibile (risolvi_scalare.m lo segnala).
%
%   f7 come vincolo: la soglia si impone su sum_s len_s phi_s. Poiche'
%   phi_s >= n_s(n_s-1)/2 (tangenti), esiste un phi che rispetta la soglia
%   se e solo se il vero valore di f7 la rispetta: il vincolo e' esatto.
%
%   Termine aggiuntivo (sviluppo oltre la tesi). Con rho > 0 l'obiettivo
%   diventa  fn_h(x) + rho * sum_{i ~= h} fn_i(x):  tra le soluzioni che
%   realizzano lo stesso fn_h si preferiscono quelle migliori negli altri
%   obiettivi, e ogni soluzione ottima e' un ottimo FORTE di Pareto (e' la
%   stessa idea del termine aumentato di Chebyshev). Con rho = 0 si ha
%   esattamente il metodo descritto nella tesi.
%
%   Vettore delle variabili: z = [ x (N) ; n (K) ; phi (K) ] (formulazione
%   compatta di base_scalare.m).
%   I campi di M sono gli stessi di scalarizza_chebyshev.m.

    if nargin < 4 || isempty(rho), rho = 0; end
    N = S.N;  KA = S.KA;  noncostanti = S.noncostanti;
    if ~noncostanti(h), error('L''obiettivo f%d e'' costante su X: non puo'' essere minimizzato.', h); end
    soglie = soglie(:)';
    altri = noncostanti;  altri(h) = false;     % obiettivi diversi da h, non costanti
    vinc = find(altri & isfinite(soglie));      % obiettivi con una soglia

    % ---- obiettivo:  fn_h + rho * sum_{i ~= h} fn_i ---------------------------
    M.f = [S.Nx(:, h) + rho * sum(S.Nx(:, altri), 2); ...
           S.Naux(:, h) + rho * sum(S.Naux(:, altri), 2)];
    M.costante0 = -S.n0(h) - rho * sum(S.n0(altri));

    % ---- vincoli  fn_i <= eps_i ---------------------------------------------
    Ae = [sparse(S.Nx(:, vinc)'), sparse(S.Naux(:, vinc)')];
    be = (soglie(vinc) + S.n0(vinc))';

    M.A   = [S.A; Ae];
    M.b   = [S.b; be];
    M.Aeq = S.Aeq;  M.beq = S.beq;
    M.lb  = S.lb;   M.ub  = S.ub;
    M.intcon = [1:N, N + find(S.intAux)'];     % intere: x e n
    M.Aextra = Ae;
    M.bextra = be;

    M.N = N;  M.K = S.K;
    M.seg = [zeros(N, 1); S.segAux];            % segmento di ogni colonna (0 = nessuno)
    M.libere = false(N + KA, 1);                % nessuna variabile sempre libera
    M.completa = @(p) completa(S, p);
    M.valore = @(p) M.f' * completa(S, p) + M.costante0;
    M.ammissibile = @(p) rispetta(S, vinc, soglie, p);
end

% -------------------------------------------------------------------------
function z = completa(S, p)
% vettore completo z = [x; n; phi] dell'assegnazione p
    [x, aux] = completa_soluzione(S, p);
    z = [x; aux];
end

function ok = rispetta(S, vinc, soglie, p)
% vero se l'assegnazione p rispetta tutte le soglie
    [~, ~, fn] = completa_soluzione(S, p);
    ok = all(fn(vinc) <= soglie(vinc) + 1e-7);
end
