function c = contributi_ipervolume(P, r, quali)
% CONTRIBUTI_IPERVOLUME  Contributo esclusivo all'ipervolume (calcolo esatto).
%
%   c = contributi_ipervolume(P, r)          contributi di tutti i punti
%   c = contributi_ipervolume(P, r, quali)   solo dei punti di indice "quali"
%
%   P   matrice n x k: punti (obiettivi da minimizzare, normalizzati)
%   r   punto di riferimento 1 x k
%   c   vettore colonna: c(h) = contributo del punto quali(h),
%           delta(p) = HI(P; r) - HI(P \ {p}; r)       (definizione della tesi)
%
%   La parte della scatola [p, r] dominata anche da un altro punto q e' la
%   scatola [max(p,q), r] (massimo componente per componente). Quindi
%       delta(p) = vol[p, r] - HI( { max(p, q) : q in P, q ~= p } ; r ),
%   e basta un ipervolume (ipervolume.m) per ogni punto.

    n = size(P, 1);
    if nargin < 3, quali = 1:n; end
    c = zeros(numel(quali), 1);
    for h = 1:numel(quali)
        i = quali(h);
        scatola = prod(max(r - P(i, :), 0));            % vol[p, r]
        if scatola == 0 || n == 1, c(h) = scatola; continue; end
        limitati = max(P([1:i-1, i+1:n], :), P(i, :));  % punti max(p, q)
        c(h) = max(scatola - ipervolume(limitati, r, 'esatto'), 0);
    end
end
