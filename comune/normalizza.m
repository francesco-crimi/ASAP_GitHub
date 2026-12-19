function Fn = normalizza(F, zid, antiId)

% NORMALIZZA  Normalizzazione min-max degli obiettivi con ideale e anti-ideale.
%
%   Fn = normalizza(F, zid, antiId)
%
%   Per ogni obiettivo k (forma "da minimizzare", con -f6):
%
%       Fn(:,k) = ( F(:,k) - zid(k) ) / ( antiId(k) - zid(k) )
%
%   
%   Un obiettivo costante (antiId(k) = zid(k), es. f3 a Trapani) non porta
%   informazione: la sua colonna normalizzata vale 0.
%   Se ideale e anti-ideale sono approssimati, una soluzione puo' cadere appena
%   fuori da [0,1]: il valore NON viene troncato (verrebbe nascosta
%   un'informazione utile), ma mostra_risultati.m lo segnala.

    den = antiId - zid;
    costante = (den == 0);
    den(costante) = 1;
    Fn = (F - zid) ./ den;
    Fn(:, costante) = 0;
end
