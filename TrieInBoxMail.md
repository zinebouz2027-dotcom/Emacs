* Context
** allTag.csv constitué suivant le pattern
Tag;Mail;type;
Exemple
@AgnesFRISCH;agnes.frisch@stago.com;personne;
**
* Objectif
Fait une fonction lisp qui manipule le buffer courant :
** Modifie les lignes commençant par '** TODO ' suivant le ou les mail(s) à la fin si
*** Remplace les Mail avec le Tag suivant le fichier allTag.csv
*** fabien.prestavoine@stago.com
remplace TODO en NEXT et efface le mail
*** fabien.prestavoine@gmail.com ou fabien.p2027@gmail.com :
remplace TODO en NEXT et efface le mail
*** autre
remplace TODO en DELEGATED
remplace suivant le fichier allTag.csv le mail par le Tag
chaque tag est encadré par ':'
les ':' ne doivent pas être doublé
** Efface les lignes avec le pattern
    "C1 - General",
    "Bonjour",
    "Merci",
    "Fabien Prestavoine",
    "Directeur Opérationnel R&D Applications Logicielles",
    "125 Avenue Louis Roche",
    "Fabien\.prestavoine@stago\.com",
    "www\.stago\.fr",
    "^Avant d'imprimer",
    "^Always think ",
    "^De",
    "^Envoyé",
    "^À",
    "^Cc",
    "^Objet",
    "^From",
    "^Sent",
    "^Subject",
    "^Cordialement",
    "^<.*@.*>",
** Ecrit à la fin du fichier les transformations dans une nouvelle section niveau org-mode appelé * INFO
*** si erreur, indique clairement
*** si ok, indique clairement
*** Fait un résumé en début de cette section
