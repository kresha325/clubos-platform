import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";

initializeApp();
const db = getFirestore();

function requiredString(value: unknown, field: string, maxLength: number): string {
  if (typeof value !== "string") {
    throw new HttpsError("invalid-argument", `${field} is required.`);
  }
  const normalized = value.trim();
  if (!normalized || normalized.length > maxLength) {
    throw new HttpsError("invalid-argument", `${field} must be 1-${maxLength} characters.`);
  }
  return normalized;
}

function makeSlug(value: string): string {
  return value.normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 48);
}

/**
 * Creates a tenant, its owner membership, and the user's membership index
 * atomically. Clients cannot write any of these documents directly.
 */
export const createClub = onCall({ region: "europe-west1", enforceAppCheck: true }, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in before creating a club.");
  }

  const uid = request.auth.uid;
  const name = requiredString(request.data?.name, "name", 100);
  const requestedSlug = typeof request.data?.slug === "string"
    ? request.data.slug
    : name;
  const slug = makeSlug(requiredString(requestedSlug, "slug", 100));

  if (slug.length < 3) {
    throw new HttpsError("invalid-argument", "The club slug must contain at least 3 valid characters.");
  }

  const clubRef = db.collection("clubs").doc();
  const slugRef = db.collection("clubSlugs").doc(slug);
  const memberRef = clubRef.collection("members").doc(uid);
  const membershipRef = db.collection("userMemberships").doc(uid)
    .collection("clubs").doc(clubRef.id);

  await db.runTransaction(async (tx) => {
    const existingSlug = await tx.get(slugRef);
    if (existingSlug.exists) {
      throw new HttpsError("already-exists", "This club website address is already taken.");
    }

    const now = FieldValue.serverTimestamp();
    tx.create(slugRef, { clubId: clubRef.id, createdAt: now });
    tx.create(clubRef, {
      name,
      slug,
      ownerId: uid,
      status: "active",
      createdAt: now,
      updatedAt: now,
    });
    tx.create(memberRef, {
      uid,
      email: normalizedEmail(request.auth.token.email),
      role: "owner",
      status: "active",
      createdAt: now,
      createdBy: uid,
    });
    tx.create(membershipRef, {
      clubId: clubRef.id,
      clubName: name,
      role: "owner",
      status: "active",
      createdAt: now,
    });
  });

  return { clubId: clubRef.id, slug };
});

const INVITABLE_ROLES = ["admin", "editor", "coach"] as const;
type ClubRole = typeof INVITABLE_ROLES[number];

function normalizedEmail(value: unknown): string {
  if (typeof value !== "string") {
    throw new HttpsError("invalid-argument", "A valid email address is required.");
  }
  const email = value.trim().toLowerCase();
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError("invalid-argument", "A valid email address is required.");
  }
  return email;
}

function requestedRole(value: unknown): ClubRole {
  if (typeof value !== "string" ||
      !INVITABLE_ROLES.includes(value as ClubRole)) {
    throw new HttpsError("invalid-argument", "Role must be admin, editor, or coach.");
  }
  return value as ClubRole;
}

/**
 * Creates a time-limited invitation. Delivery is intentionally not attempted
 * here; the returned invitation ID can be used by a trusted email delivery
 * integration in a later step.
 */
export const inviteClubMember = onCall(
  { region: "europe-west1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in before inviting members.");
    }
    const clubId = requiredString(request.data?.clubId, "clubId", 128);
    const email = normalizedEmail(request.data?.email);
    const role = requestedRole(request.data?.role);
    const callerUid = request.auth.uid;
    const callerEmail = normalizedEmail(request.auth.token.email);

    const clubRef = db.collection("clubs").doc(clubId);
    const callerRef = clubRef.collection("members").doc(callerUid);
    const invitationRef = clubRef.collection("invitations").doc();

    const callerSnapshot = await callerRef.get();
    if (!callerSnapshot.exists || callerSnapshot.data()?.status !== "active") {
      throw new HttpsError("permission-denied", "You are not an active member of this club.");
    }
    const callerRole = callerSnapshot.data()?.role;
    if (callerRole !== "owner" && callerRole !== "admin") {
      throw new HttpsError("permission-denied", "Only owners and administrators can invite members.");
    }
    if (callerRole === "admin" && role === "admin") {
      throw new HttpsError("permission-denied", "Administrators cannot invite other administrators.");
    }

    const targetMemberQuery = await clubRef.collection("members")
      .where("email", "==", email)
      .limit(1)
      .get();
    if (!targetMemberQuery.empty) {
      throw new HttpsError("already-exists", "This email is already a club member.");
    }

    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
    await invitationRef.create({
      clubId,
      email,
      role,
      status: "pending",
      createdBy: callerUid,
      createdByEmail: callerEmail,
      createdAt: FieldValue.serverTimestamp(),
      expiresAt,
    });

    return {
      invitationId: invitationRef.id,
      expiresAt: expiresAt.toISOString(),
    };
  },
);

export const acceptClubInvitation = onCall(
  { region: "europe-west1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in before accepting an invitation.");
    }
    const email = normalizedEmail(request.auth.token.email);
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before accepting an invitation.");
    }
    const clubId = requiredString(request.data?.clubId, "clubId", 128);
    const invitationId = requiredString(request.data?.invitationId, "invitationId", 128);
    const uid = request.auth.uid;

    const clubRef = db.collection("clubs").doc(clubId);
    const invitationRef = clubRef.collection("invitations").doc(invitationId);
    const memberRef = clubRef.collection("members").doc(uid);
    const membershipRef = db.collection("userMemberships").doc(uid)
      .collection("clubs").doc(clubId);

    await db.runTransaction(async (tx) => {
      const invitationSnapshot = await tx.get(invitationRef);
      const clubSnapshot = await tx.get(clubRef);
      const memberSnapshot = await tx.get(memberRef);
      if (!invitationSnapshot.exists || !clubSnapshot.exists) {
        throw new HttpsError("not-found", "Invitation or club was not found.");
      }
      const invitation = invitationSnapshot.data()!;
      const expiresAt = invitation.expiresAt?.toDate?.() as Date | undefined;
      if (invitation.status !== "pending" || !expiresAt || expiresAt.getTime() <= Date.now()) {
        throw new HttpsError("failed-precondition", "This invitation has expired or was already used.");
      }
      if (invitation.email !== email) {
        throw new HttpsError("permission-denied", "This invitation belongs to a different email address.");
      }
      if (memberSnapshot.exists) {
        throw new HttpsError("already-exists", "You are already a member of this club.");
      }

      const role = requestedRole(invitation.role);
      const club = clubSnapshot.data()!;
      tx.create(memberRef, {
        uid,
        email,
        role,
        status: "active",
        createdAt: FieldValue.serverTimestamp(),
        createdBy: invitation.createdBy,
      });
      tx.create(membershipRef, {
        clubId,
        clubName: club.name,
        role,
        status: "active",
        createdAt: FieldValue.serverTimestamp(),
      });
      tx.update(invitationRef, {
        status: "accepted",
        acceptedBy: uid,
        acceptedAt: FieldValue.serverTimestamp(),
      });
    });

    return { clubId, status: "accepted" };
  },
);


async function requireClubManager(clubId: string, uid: string) {
  const memberRef = db.collection("clubs").doc(clubId).collection("members").doc(uid);
  const snapshot = await memberRef.get();
  if (!snapshot.exists || snapshot.data()?.status !== "active" ||
      !["owner", "admin"].includes(snapshot.data()?.role)) {
    throw new HttpsError("permission-denied", "Only active owners and administrators can manage members.");
  }
  return snapshot.data()!;
}

async function writeClubAudit(
  clubId: string,
  actorUid: string,
  action: string,
  targetUid: string,
  details: Record<string, unknown> = {},
) {
  await db.collection("clubs").doc(clubId).collection("auditLogs").add({
    action,
    actorUid,
    targetUid,
    details,
    createdAt: FieldValue.serverTimestamp(),
  });
}

export const updateClubMemberRole = onCall(
  { region: "europe-west1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    const clubId = requiredString(request.data?.clubId, "clubId", 128);
    const targetUid = requiredString(request.data?.targetUid, "targetUid", 128);
    const role = requestedRole(request.data?.role);
    const actorUid = request.auth.uid;
    const actor = await requireClubManager(clubId, actorUid);
    const memberRef = db.collection("clubs").doc(clubId).collection("members").doc(targetUid);
    const target = await memberRef.get();
    if (!target.exists || target.data()?.status !== "active") {
      throw new HttpsError("not-found", "Active club member not found.");
    }
    const currentRole = target.data()?.role;
    if (currentRole === "owner" || targetUid === actorUid) {
      throw new HttpsError("failed-precondition", "The owner or your own role cannot be changed here.");
    }
    if (actor.role !== "owner" && (role === "admin" || currentRole === "admin")) {
      throw new HttpsError("permission-denied", "Only the owner can manage administrator roles.");
    }

    await db.runTransaction(async (tx) => {
      tx.update(memberRef, { role, updatedAt: FieldValue.serverTimestamp(), updatedBy: actorUid });
      tx.set(db.collection("userMemberships").doc(targetUid).collection("clubs").doc(clubId), {
        role,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
      const auditRef = db.collection("clubs").doc(clubId).collection("auditLogs").doc();
      tx.create(auditRef, {
        action: "member.role.updated",
        actorUid,
        targetUid,
        details: { from: currentRole, to: role },
        createdAt: FieldValue.serverTimestamp(),
      });
    });
    return { clubId, targetUid, role };
  },
);

export const deactivateClubMember = onCall(
  { region: "europe-west1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    const clubId = requiredString(request.data?.clubId, "clubId", 128);
    const targetUid = requiredString(request.data?.targetUid, "targetUid", 128);
    const actorUid = request.auth.uid;
    const actor = await requireClubManager(clubId, actorUid);
    const memberRef = db.collection("clubs").doc(clubId).collection("members").doc(targetUid);
    const target = await memberRef.get();
    if (!target.exists || target.data()?.status !== "active") {
      throw new HttpsError("not-found", "Active club member not found.");
    }
    const targetRole = target.data()?.role;
    if (targetRole === "owner" || targetUid === actorUid) {
      throw new HttpsError("failed-precondition", "The owner cannot be deactivated and you cannot deactivate yourself.");
    }
    if (actor.role !== "owner" && targetRole === "admin") {
      throw new HttpsError("permission-denied", "Only the owner can deactivate an administrator.");
    }

    await db.runTransaction(async (tx) => {
      tx.update(memberRef, { status: "inactive", deactivatedAt: FieldValue.serverTimestamp(), deactivatedBy: actorUid });
      tx.set(db.collection("userMemberships").doc(targetUid).collection("clubs").doc(clubId), {
        status: "inactive",
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
      const auditRef = db.collection("clubs").doc(clubId).collection("auditLogs").doc();
      tx.create(auditRef, {
        action: "member.deactivated",
        actorUid,
        targetUid,
        details: { previousRole: targetRole },
        createdAt: FieldValue.serverTimestamp(),
      });
    });
    return { clubId, targetUid, status: "inactive" };
  },
);

export const revokeClubInvitation = onCall(
  { region: "europe-west1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    const clubId = requiredString(request.data?.clubId, "clubId", 128);
    const invitationId = requiredString(request.data?.invitationId, "invitationId", 128);
    const actorUid = request.auth.uid;
    await requireClubManager(clubId, actorUid);
    const invitationRef = db.collection("clubs").doc(clubId).collection("invitations").doc(invitationId);
    const invitation = await invitationRef.get();
    if (!invitation.exists || invitation.data()?.status !== "pending") {
      throw new HttpsError("not-found", "Pending invitation not found.");
    }
    await invitationRef.update({
      status: "revoked",
      revokedBy: actorUid,
      revokedAt: FieldValue.serverTimestamp(),
    });
    await writeClubAudit(clubId, actorUid, "invitation.revoked", invitationId);
    return { invitationId, status: "revoked" };
  },
);
