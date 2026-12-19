function [F, viol] = valuta(mdl, p)
% VALUTA  Vettore obiettivo e numero di violazioni di una soluzione.
%
%   [F, viol] = valuta(mdl, p)
%
%   mdl   modello dello scalo (costruisci_modello.m)
%   p     assegnazione: p(v) = indice dello stand della coppia di voli v
%
%   F     vettore 1 x 7: (f1, f2, f3, f4, f5, -f6, f7), tutti da minimizzare
%   viol  numero di coppie di voli che violano un vincolo (0 = ammissibile)
%
%   ARROTONDAMENTO. Gli obiettivi sono somme di numeri decimali (costi,
%   tempi d_s/80, ...) e il calcolo in virgola mobile introduce errori
%   dell'ordine di 1e-13: lo stesso valore puo' risultare 33.3 in una
%   soluzione e 33.299999999999955 in un'altra. Senza correzione i
%   confronti esatti (dominanza, unique, archivio) considerano diversi due
%   vettori uguali, e l'archivio finisce per contenere copie dello stesso
%   punto e punti in realta' dominati. Per questo F viene arrotondato a 6
%   cifre decimali: i valori veri hanno al piu' 4 decimali (ad esempio f4
%   e' una somma di multipli di 0,0125), quindi l'arrotondamento elimina
%   solo l'errore numerico e non cambia alcun valore.

    m = mdl.m;  n = mdl.n;
    idx = (1:m)' + (p(:) - 1) * m;          % indici di (v, p(v))

    F = zeros(1, 7);
    for k = 1:6                             % obiettivi lineari: somma dei coefficienti
        F(k) = sum(mdl.COEF(idx + (k - 1) * m * n));
    end
    [C, F(7)] = conflitti_e_interferenze(mdl, p);
    F = round(F, 6);                        % via l'errore di arrotondamento (vedi sopra)
    viol = nnz(C) / 2;                      % C e' simmetrica: ogni coppia compare due volte
end
