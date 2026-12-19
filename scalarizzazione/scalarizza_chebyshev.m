function M = scalarizza_chebyshev(S, w, rho, tau)
% SCALARIZZA_CHEBYSHEV  MILP della scalarizzazione di Chebyshev aumentata.
%
%   M = scalarizza_chebyshev(S, w, rho, tau)
%
%   S     parte comune (base_scalare.m)
%   w     vettore di pesi 1 x 7 (w_r >= 0, somma 1)
%   rho   coefficiente del termine aumentato (rho > 0 piccolo)
%   tau   scostamento del punto di riferimento dal vettore ideale, in
%         unita' normalizzate (predefinito 0)
%
%   E' il problema (eq. "aug_chebychev" della tesi) scritto sugli obiettivi
%   normalizzati fn_r, con punto di riferimento
%
%       z_r = zid_r - tau * (antiId_r - zid_r)      (normalizzato: -tau):
%
%       min   max_r  w_r ( fn_r(x) + tau )  +  rho * sum_r ( fn_r(x) + tau )
%       s.t.  x in X.
%
%   Con tau = 0 il riferimento e' il vettore ideale; con tau > 0 e' un punto
%   strettamente migliore di ogni vettore obiettivo (z_r < f_r(x)), come
%   richiede la definizione della tesi: e' la scelta prudente quando alcune
%   componenti del vettore ideale sono soltanto approssimate.
%
%   Il massimo si linearizza con una variabile continua alpha:
%
%       min   alpha + rho * sum_r fn_r(x)                  (+ costante)
%       s.t.  w_r ( fn_r(x) + tau ) <= alpha     per ogni r con w_r > 0
%             [x; n; phi] nella regione di base_scalare.m
%
%   Poiche' rho > 0, f7 compare sempre in un termine da minimizzare: le
%   variabili phi_s scendono fino a n_s(n_s-1)/2 e la formulazione e' esatta
%   (n_s = B(s,:) x e' fissata dal vincolo di uguaglianza di base_scalare.m).
%   Per il Teorema "aug_chebychev" ogni soluzione ottima e' un ottimo forte
%   di Pareto. Gli obiettivi costanti su X non entrano nel problema.
%
%   Vettore delle variabili: z = [ x (N) ; n (K) ; phi (K) ; alpha (1) ]
%   (formulazione compatta di base_scalare.m).
%   Campi di M (gli stessi per ogni metodo di scalarizzazione):
%     f, A, b, Aeq, beq, lb, ub, intcon   problema lineare intero (milp_cplex.m)
%     Aextra, bextra  soli vincoli aggiuntivi rispetto a S (per scrittura LP veloce)
%     costante0     costante da sommare a f' * z per avere il valore scalare
%     seg, libere   informazioni per la ricerca a vicinato (lns_scalare.m)
%     completa      p -> z   (vettore completo di un'assegnazione p)
%     valore        p -> valore della funzione scalarizzante
%     ammissibile   p -> vero se p rispetta i vincoli aggiunti dal metodo
%                   (qui sempre vero: Chebyshev non aggiunge vincoli su x)

    if nargin < 4 || isempty(tau), tau = 0; end
    N = S.N;  KA = S.KA;  noncostanti = S.noncostanti;
    w = w(:)';  w(~noncostanti) = 0;            % peso nullo agli obiettivi costanti

    % ---- obiettivo:  alpha + rho * sum_r fn_r ------------------------------
    M.f = [rho * sum(S.Nx, 2); rho * sum(S.Naux, 2); 1];
    M.costante0 = rho * (nnz(noncostanti) * tau - sum(S.n0));

    % ---- vincoli  w_r fn_r - alpha <= -w_r tau ------------------------------
    rr = find(w > 0);
    Ac = [sparse((w(rr) .* S.Nx(:, rr))'), sparse((w(rr) .* S.Naux(:, rr))'), -ones(numel(rr), 1)];
    bc = (w(rr) .* (S.n0(rr) - tau))';

    M.A   = [S.A, sparse(size(S.A, 1), 1); Ac];
    M.b   = [S.b; bc];
    M.Aeq = [S.Aeq, sparse(size(S.Aeq, 1), 1)];
    M.beq = S.beq;
    M.lb  = [S.lb; -Inf];
    M.ub  = [S.ub; Inf];
    M.intcon = [1:N, N + find(S.intAux)'];     % intere: x e n
    M.Aextra = Ac;
    M.bextra = bc;

    M.N = N;  M.K = S.K;
    M.seg = [zeros(N, 1); S.segAux; 0];         % segmento di ogni colonna (0 = nessuno)
    M.libere = [false(N + KA, 1); true];        % alpha resta sempre libera
    M.completa = @(p) completa(S, w, tau, p);
    M.valore = @(p) M.f' * completa(S, w, tau, p) + M.costante0;
    M.ammissibile = @(p) true;
end

% -------------------------------------------------------------------------
function z = completa(S, w, tau, p)
% vettore completo z = [x; n; phi; alpha] dell'assegnazione p
    [x, aux, fn] = completa_soluzione(S, p);
    rr = w > 0;
    if any(rr), alpha = max(w(rr) .* (fn(rr) + tau)); else, alpha = 0; end
    z = [x; aux; alpha];
end
