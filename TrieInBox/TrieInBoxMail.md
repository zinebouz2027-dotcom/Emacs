* Context
** allTag.csv, localisé dans le répertoire de configuration de doom ./config/doom, constitué suivant le pattern
Tag;Mail;Type;
Exemple
@AgnesFRISCH;agnes.frisch@stago.com;personne;
**
* Objectif
Fait une fonction lisp qui manipule le buffer courant :
** Modifie les lignes commençant par '** TODO ' suivant le ou les mail(s) à la fin si
*** Remplace les Mail avec le Tag suivant le fichier allTag.csv en séparant avec ':'
**** si Tag est vide
remplace TODO en NEXT et efface le mail
**** Si Tag est non vide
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
    "🟡 C1".
** Efface les lignes exactement:
"EXTERNAL email: Do not click on links or attachments unless you recognize the",
"sender and know the content is safe."
** Apprès avoir effacer les lignes
*** Lorsque Body est vide contient uniquement
effacer la ligne Body et la ligne du dessus pour avoir un corps vide. Exemple
"
** Avant
*** TODO XXX
**** https://outlook.office365.com/owa/?ItemID=AAMkAGFhYzUxNThhLTg3ZjQtNDljNy05ZTMwLTY4MjU0NjIwYzJjZQBGAAAAAABsHakZB8o3QLCFlUzvQxQQBwAHZ7TIQsknQrEGplOCsXH8AALfGERzAAAHZ7TIQsknQrEGplOCsXH8AArHDTWHAAA%3D&exvsurl=1&viewmodel=ReadMessageItem
*** Body
EXTERNAL email: Do not click on links or attachments unless you recognize the
sender and know the content is safe.
** Apres
*** TODO XXX
"
** Ecrit à la fin du fichier les transformations dans une nouvelle section niveau org-mode appelé * Output
*** si erreur, indique clairement
*** si ok, indique clairement
*** liste tout les changements
** Ajoute des traces, uniquement dans un mode debug, afin que je puisse t'aider à debogger
dis moi comment lancer ce mode
** Test
le fichier
*** 'InBoxMail.txt' contient un exemple source
*** 'InBoxMailResult.txt' contient le résultat attendu du fichier 'InBoxMail.txt'
sauf pour '* Résumé' que je te laisse compléter
