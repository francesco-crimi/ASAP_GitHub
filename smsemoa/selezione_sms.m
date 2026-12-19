function [via, contributoH, nCalc] = selezione_sms(Fn, R, contributoH, r)
% SELEZIONE_SMS  Individuo da eliminare in SMS-EMOA (minimo contributo all'ipervolume).
%
%   [via, contributoH, nCalc] = selezione_sms(Fn, R, contributoH, r)
%
%   Fn           matrice (N+1) x k: obiettivi normalizzati di U = P U {q};
%                il candidato q e' l'ULTIMA riga
%   R            indici degli individui dell'ultimo livello di U
%   contributoH  (ingresso) vettore N x 1: contributi all'ipervolume gia'
%                noti degli individui di P (NaN = non noto), restituiti
%                dalla chiamata precedente
%   r            punto di riferimento 1 x k
%   via          indice (in U) dell'individuo da eliminare
%   contributoH  (uscita) contributi noti degli N individui che restano
%                (NaN = da ricalcolare)
%   nCalc        numero di contributi calcolati in questa chiamata
%
%   Se l'ultimo livello non e' l'intera U, i contributi si calcolano solo
%   al suo interno (schema della tesi) e non si conserva nulla.
%   Se invece tutti gli individui stanno in un unico livello (caso normale
%   con molti obiettivi), ricalcolare ogni volta N+1 contributi esatti
%   sarebbe troppo lento. Si conservano allora i contributi gia' calcolati
%   e si ricalcolano solo quelli che possono essere cambiati:
%     - aggiungendo q, il contributo di p cambia solo se q domina una parte
%       della regione "esclusiva" di p; non cambia di sicuro se esiste un
%       terzo punto s <= max(p, q), perche' allora la scatola [max(p,q), r]
%       era gia' interamente dominata da s;
%     - togliendo un punto x vale la stessa regola con x al posto di q.
%   Il risultato e' identico a quello del ricalcolo completo.

    tol = 1e-12;
    n = size(Fn, 1);
    if numel(R) < n
        % ---- piu' livelli: conta solo l'ultimo -----------------------------
        if numel(R) == 1
            via = R;  nCalc = 0;
        else
            c = contributi_ipervolume(Fn(R, :), r);
            nCalc = numel(R);
            minimi = find(c <= min(c) + tol);
            via = R(minimi(randi(numel(minimi))));
        end
        contributoH = nan(n - 1, 1);
        return;
    end
    % ---- un solo livello: contributi conservati ---------------------------
    vecchi = contributoH;
    toccatiQ = coinvolti(Fn, n);                % cambiati dall'arrivo di q
    c = [contributoH; NaN];
    c(toccatiQ) = NaN;
    daCalcolare = find(isnan(c));
    c(daCalcolare) = contributi_ipervolume(Fn, r, daCalcolare);
    nCalc = numel(daCalcolare);
    minimi = find(c <= min(c) + tol);
    via = minimi(randi(numel(minimi)));
    if via == n
        % eliminato il candidato: per gli altri tornano i valori precedenti
        contributoH = c(1:n-1);
        contributoH(toccatiQ(1:n-1)) = vecchi(toccatiQ(1:n-1));
    else
        c(coinvolti(Fn, via)) = NaN;            % cambiati dall'uscita di "via"
        c(via) = [];
        contributoH = c;
    end
end

% =========================================================================
function tocc = coinvolti(P, i)
% tocc(p) = vero se il contributo del punto p puo' cambiare quando il punto
% i viene aggiunto o tolto: cioe' se NESSUN terzo punto s soddisfa
% s <= max(p, i) in ogni componente.
    n = size(P, 1);
    tocc = false(n, 1);
    for p = 1:n
        if p == i
            continue; 
        end
        M = max(P(p, :), P(i, :));
        coperto = all(P <= M, 2);
        coperto([p i]) = false;
        tocc(p) = ~any(coperto);
    end
end
