package fr.asys.todo_android

import org.eclipse.jgit.api.Git
import org.eclipse.jgit.api.ResetCommand
import org.eclipse.jgit.api.errors.TransportException
import org.eclipse.jgit.lib.Constants
import org.eclipse.jgit.lib.PersonIdent
import org.eclipse.jgit.transport.RefSpec
import org.eclipse.jgit.transport.RemoteRefUpdate
import org.eclipse.jgit.transport.UsernamePasswordCredentialsProvider
import java.io.File

/**
 * Pont git pour la synchronisation. Il ne fait que de la plomberie (clone/fetch/
 * commit/push) ; la fusion des données reste dans le code Dart.
 */
object GitBridge {
    private fun creds(args: Map<*, *>) = UsernamePasswordCredentialsProvider(
        (args["user"] as? String).orEmpty().ifBlank { "git" },
        (args["token"] as? String).orEmpty(),
    )

    fun describe(e: Throwable): String {
        val msg = e.message ?: e.javaClass.simpleName
        return when {
            msg.contains("Authentication is required") || msg.contains("not authorized") ||
                msg.contains("401") || msg.contains("403") ->
                "authentification refusée : vérifie le token et ses droits sur le dépôt"
            msg.contains("not found") || msg.contains("404") -> "dépôt introuvable : vérifie l'adresse"
            e is java.net.UnknownHostException || msg.contains("UnknownHost") -> "réseau indisponible"
            else -> msg
        }
    }

    fun handle(method: String, args: Map<*, *>): Any? = when (method) {
        "detectBranch" -> detectBranch(args)
        "prepare" -> prepare(args)
        "commitPush" -> commitPush(args)
        "reset" -> { File(args["dir"] as String).deleteRecursively(); true }
        else -> throw IllegalArgumentException("méthode inconnue : $method")
    }

    /** Branche par défaut du dépôt distant ("main" si le dépôt est vide). */
    private fun detectBranch(args: Map<*, *>): String {
        val refs = Git.lsRemoteRepository()
            .setRemote(args["remote"] as String)
            .setCredentialsProvider(creds(args))
            .setHeads(true)
            .call()
        val head = Git.lsRemoteRepository()
            .setRemote(args["remote"] as String)
            .setCredentialsProvider(creds(args))
            .setHeads(false).setTags(false)
            .call()
            .firstOrNull { it.name == Constants.HEAD }
        val target = head?.target?.name?.removePrefix(Constants.R_HEADS)
        if (!target.isNullOrBlank() && target != Constants.HEAD) return target
        val names = refs.map { it.name.removePrefix(Constants.R_HEADS) }
        return when {
            "main" in names -> "main"
            "master" in names -> "master"
            names.isNotEmpty() -> names.first()
            else -> "main"
        }
    }

    private fun open(args: Map<*, *>): Git {
        val dir = File(args["dir"] as String)
        dir.mkdirs()
        val branch = args["branch"] as String
        val git = if (File(dir, ".git").exists()) Git.open(dir)
        else Git.init().setDirectory(dir).setInitialBranch(branch).call()
        val cfg = git.repository.config
        cfg.setString("remote", "origin", "url", args["remote"] as String)
        cfg.setString("remote", "origin", "fetch", "+refs/heads/*:refs/remotes/origin/*")
        cfg.setString("user", null, "name", "Todo")
        cfg.setString("user", null, "email", "todo@localhost")
        cfg.save()
        return git
    }

    /** Récupère le dépôt distant et aligne la copie de travail dessus. Renvoie vrai si la branche existe. */
    private fun prepare(args: Map<*, *>): Boolean {
        val branch = args["branch"] as String
        open(args).use { git ->
            git.fetch()
                .setRemote("origin")
                .setRemoveDeletedRefs(true)
                .setCredentialsProvider(creds(args))
                .call()
            val remoteRef = git.repository.findRef("refs/remotes/origin/$branch") ?: return false
            git.checkout().setName(branch).setCreateBranch(git.repository.findRef("refs/heads/$branch") == null)
                .setStartPoint("origin/$branch").setForced(true).call()
            git.reset().setMode(ResetCommand.ResetType.HARD).setRef(remoteRef.name).call()
            return true
        }
    }

    /** Commit de tout ce qui a changé puis push. Renvoie "ok", "unchanged" ou "rejected". */
    private fun commitPush(args: Map<*, *>): String {
        val branch = args["branch"] as String
        open(args).use { git ->
            git.add().addFilepattern(".").call()
            git.add().setUpdate(true).addFilepattern(".").call()
            val dirty = !git.status().call().isClean
            if (dirty) {
                git.commit()
                    .setMessage(args["message"] as String)
                    .setAuthor(PersonIdent("Todo", "todo@localhost"))
                    .setCommitter(PersonIdent("Todo", "todo@localhost"))
                    .call()
            }
            if (git.repository.resolve(Constants.HEAD) == null) return "unchanged"
            val results = git.push()
                .setRemote("origin")
                .setRefSpecs(RefSpec("HEAD:refs/heads/$branch"))
                .setCredentialsProvider(creds(args))
                .call()
            for (r in results) {
                for (u in r.remoteUpdates) {
                    when (u.status) {
                        RemoteRefUpdate.Status.OK -> return "ok"
                        RemoteRefUpdate.Status.UP_TO_DATE -> return "unchanged"
                        RemoteRefUpdate.Status.REJECTED_NONFASTFORWARD,
                        RemoteRefUpdate.Status.REJECTED_REMOTE_CHANGED -> return "rejected"
                        else -> throw TransportException("envoi refusé (${u.status}) ${u.message ?: ""}".trim())
                    }
                }
            }
            return "ok"
        }
    }
}
