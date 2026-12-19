function E = genera_soglie(noncostanti, h, livelli, nMax)
% GENERA_SOGLIE  Vettori di soglie per il metodo degli epsilon-vincoli.
%
%   E = genera_soglie(noncostanti, h, livelli, nMax)
%
%   noncostanti  vettore logico 1 x 7: vero per gli obiettivi non costanti
%   h            obiettivo da minimizzare (non riceve soglia)
%   livelli      valori ammessi per ogni soglia, sugli obiettivi normalizzati
%                (es. [0.25 0.5 0.75 1]: 1 = vettore anti-ideale, cioe'
%                soglia larga)
%   nMax         numero massimo di vettori di soglie
%
%   E            matrice (n. vettori) x 7: ogni riga e' un vettore di soglie;
%                Inf nella colonna h e in quelle degli obiettivi costanti
%
%   Le soglie formano una griglia regolare: ogni obiettivo diverso da h
%   assume tutti i valori di "livelli", per un totale di L^q combinazioni
%   (L livelli, q obiettivi vincolati). Se sono piu' di nMax se ne estrae a
%   caso un sottoinsieme di nMax (usa il generatore corrente: fissare
%   rng(seme) prima della chiamata). La combinazione con tutte le soglie al
%   livello piu' alto e' sempre presente: e' il problema meno vincolato.
%
%   Le righe di E sono ordinate dalle soglie piu' larghe alle piu' strette
%   (somma decrescente dei livelli): questo massimizza i casi risolti in 0 s
%   in costruisci_frontiera.m (riuso di ottimi certificati e pruning per
%   inammissibilita').

    col = find(noncostanti);  col(col == h) = [];  % obiettivi che ricevono una soglia
    q = numel(col);  L = numel(livelli);
    livelli = sort(livelli(:)');
    tot = L ^ q;                                % numero di combinazioni
    ultima = tot;                               % indice della combinazione "tutte al massimo"
    if tot <= nMax
        scelte = (1:tot)';
    else
        scelte = [ultima; randperm(tot - 1, nMax - 1)'];
    end
    % la combinazione numero c corrisponde alle cifre di (c - 1) in base L
    E = inf(numel(scelte), 7);
    resto = scelte - 1;
    for j = 1:q
        cifra = mod(resto, L);                  % livello (0, ..., L-1) dell'obiettivo col(j)
        E(:, col(j)) = livelli(cifra + 1)';
        resto = floor(resto / L);
    end

    % ordinamento dalle soglie piu' larghe alle piu' strette
    if ~isempty(col)
        [~, ord] = sort(sum(E(:, col), 2), 'descend');
        E = E(ord, :);
    end
end
