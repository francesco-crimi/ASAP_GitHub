function figlio = genera_figlio(mdl, g1, g2, pc, pm, passiRip)
% GENERA_FIGLIO  Discendente di due genitori: ricombinazione, mutazione, riparazione.
%
%   figlio = genera_figlio(mdl, g1, g2, pc, pm, passiRip)
%
%   Operatori di variazione comuni a NSGA-II, MOEA/D e SMS-EMOA, raccolti
%   in una funzione perche' i tre algoritmi li usino identici (confronto
%   alla pari):
%     - ricombinazione "a taglio temporale" (con probabilita' pc): si
%       estrae un istante della giornata; i voli che iniziano prima
%       ereditano lo stand dal primo genitore, gli altri dal secondo.
%       Rispetto a un taglio casuale dei geni, due pezzi di giornata gia'
%       ammissibili possono entrare in conflitto solo vicino al taglio;
%     - mutazione: ogni volo, con probabilita' pm, viene spostato su uno
%       stand compatibile scelto a caso;
%     - riparazione dei vincoli violati (ripara.m).
%   g1, g2    genitori (vettori 1 x m: stand di ogni coppia di voli)
%   pc        probabilita' di ricombinazione
%   pm        probabilita' di mutazione di ciascun volo
%   passiRip  numero massimo di passi della riparazione
    m = mdl.m;
    figlio = g1;
    if rand < pc
        taglio = randi(m - 1);
        dopo = mdl.ordineTempo(taglio+1:end);
        figlio(dopo) = g2(dopo);
    end
    for v = find(rand(1, m) < pm)
        cand = mdl.cand{v};
        figlio(v) = cand(randi(numel(cand)));
    end
    figlio = ripara(mdl, figlio, passiRip);
end
