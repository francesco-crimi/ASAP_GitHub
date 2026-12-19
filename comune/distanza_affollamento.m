function c = distanza_affollamento(F)
% DISTANZA_AFFOLLAMENTO  Crowding distance degli individui di un livello R (Deb).
%
%   c = distanza_affollamento(F)
%
%   F   matrice r x k: vettori obiettivo degli individui del livello
%   c   vettore r x 1:  c(x) = (1/k) * somma_i c_i(x),  con
%
%           c_i(x) = (u_i(x) - l_i(x)) / (f_i^max - f_i^min)
%
%   l_i(x) e u_i(x) sono i valori dell'obiettivo i immediatamente sotto e
%   sopra f_i(x) all'interno del livello (-Inf e +Inf se non esistono);
%   f_i^max e f_i^min sono il massimo e il minimo dell'obiettivo i nel
%   livello (normalizzazione di Deb). Le soluzioni estreme hanno quindi
%   distanza infinita e non vengono mai scartate. 
%   Valori grandi = zona poco affollata della frontiera.
%
%   OBIETTIVI COSTANTI
%   Se un obiettivo ha lo stesso valore in tutto il
%   livello viene saltato: altrimenti due individui qualsiasi
%   riceverebbero distanza infinita senza essere davvero estremi.
%
%   PAREGGI AGLI ESTREMI
%   Se piu' individui hanno lo stesso valore minimo
%   (o massimo) dell'obiettivo i, uno solo di loro riceve distanza
%   infinita: si sceglie quello migliore sugli altri obiettivi (somma dei
%   valori normalizzati nel livello), invece del primo trovato.

    [r, k] = size(F);
    c = zeros(r, 1);
    if r == 0 
        return; 
    end

    % valori normalizzati nel livello (0 = minimo, 1 = massimo)
    lo  = min(F, [], 1);
    amp = max(F, [], 1) - lo;              % f_i^max - f_i^min
    G   = (F - lo) ./ max(amp, eps);       % eps evita la divisione per zero
    sG  = sum(G, 2);                       % usato solo per spezzare i pareggi

    for i = 1:k
        if amp(i) == 0    % obiettivo costante nel livello
            continue; 
        end       

        % ordinamento per f_i; a parita' di f_i prima chi e' migliore sugli altri
        [~, ord] = sortrows([F(:, i), sG - G(:, i)]);
        val = F(ord, i);

        % All'estremo inferiore questo va gia' bene: il primo individuo
        % riceve -Inf come vicino di sotto, quindi distanza infinita, e
        % tra i pari merito il primo e' proprio quello migliore sugli
        % altri obiettivi.
        %
        % All'estremo superiore no: l'ultimo riceve +Inf, ma tra i pari
        % merito l'ultimo e' il peggiore sugli altri obiettivi. Vogliamo
        % invece che l'Inf vada al migliore, cioe' al vero punto estremo
        % della frontiera.

        gruppo = find(val == val(end));     % posizioni con il valore massimo
        if numel(gruppo) > 1
            ord(gruppo) = ord(gruppo([2:end 1]));   % rotazione di un posto
        end

        sotto = [-Inf; val(1:end-1)];       % l_i: valore del vicino precedente
        sopra = [val(2:end); Inf];          % u_i: valore del vicino successivo
        
        c(ord) = c(ord) + (sopra - sotto) / amp(i);
    end
    c = c / k;
end
