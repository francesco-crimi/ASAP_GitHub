function [p, esito] = risolvi_scalare(M, S, mdl, p0, tempoBB, tempoLNS, oc)
% RISOLVI_SCALARE  Risolve un MILP scalarizzato con CPLEX e restituisce l'assegnazione.
%
%   [p, esito] = risolvi_scalare(M, S, mdl, p0, tempoBB, tempoLNS)
%   [p, esito] = risolvi_scalare(M, S, mdl, p0, tempoBB, tempoLNS, oc)
%
%   1) branch-and-bound di CPLEX (milp_cplex.m) per al piu' tempoBB secondi,
%      partendo da p0 se c'e' (usa la scrittura LP veloce tramite S.lpBase
%      quando disponibile);
%   2) se l'ottimo non e' dimostrato e tempoLNS > 0, ricerca a grande vicinato
%      (lns_scalare.m, anch'essa con CPLEX) per tempoLNS secondi (stato
%      "B&B + LNS"); se tempoLNS == 0, la soluzione resta quella restituita
%      da CPLEX (stato "non certificato").
%
%   oc    opzioni di CPLEX (opzioni_cplex.m); [] o assente = predefinite
%
%   esito.stato       "ottimo" | "non certificato" | "B&B + LNS" | "inammissibile" | "nessuna soluzione"
%   esito.valore      valore della funzione scalarizzante nella soluzione finale
%   esito.limite      miglior limite inferiore (best bound) dimostrato dal B&B
%   esito.gapRelPerc  gap relativo % rispetto al best bound (convenzione CPLEX:
%                     100 * max(0, val - bound) / (1e-10 + |val|); 0 se ottimo,
%                     NaN se manca soluzione o best bound)
%   esito.tempo       secondi impiegati

if nargin < 7 || isempty(oc), oc = opzioni_cplex(); end
tt = tic;
P = S.P;
z0 = [];  if ~isempty(p0), z0 = M.completa(p0); end

lpFast = [];
if isfield(S, 'lpBase') && ~isempty(S.lpBase) && isfield(M, 'Aextra')
    lpFast = struct('base', S.lpBase, 'Aextra', M.Aextra, 'bextra', M.bextra);
end

[z, ~, es] = milp_cplex(M.f, M.intcon, M.A, M.b, M.Aeq, M.beq, M.lb, M.ub, z0, oc, tempoBB, lpFast);

p = p0;
esito.limite     = -Inf;
esito.valore     = NaN;
esito.gapRelPerc = NaN;

if ~isempty(z)
    x = round(z(1:P.N));
    p = zeros(1, P.m);
    p(P.V(x == 1)) = P.S(x == 1);
end
% limite dimostrato da CPLEX su M.f'z (uguale al valore se ottimo)
if isfinite(es.limite)
    esito.limite = es.limite + M.costante0;
end

if isempty(p)
    if es.stato == "inammissibile"
        esito.stato = "inammissibile";
    else
        esito.stato = "nessuna soluzione";
    end
elseif es.stato == "ottimo" && ~isempty(z)
    esito.stato = "ottimo";
else
    if tempoLNS > 0
        p = lns_scalare(M, S, mdl, p, tempoLNS, oc);
        esito.stato = "B&B + LNS";
    else
        esito.stato = "non certificato";
    end
end

if ~isempty(p)
    esito.valore = M.valore(p);
    if esito.stato == "ottimo"
        esito.gapRelPerc = 0;
    elseif isfinite(esito.limite)
        esito.gapRelPerc = 100 * max(0, esito.valore - esito.limite) / ...
            (1e-10 + abs(esito.valore));
    end
end
esito.tempo = toc(tt);
end
