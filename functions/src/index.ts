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

function requiredId(value: unknown, field: string): string {
  const id = requiredString(value, field, 128);
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(id)) {
    throw new HttpsError("invalid-argument", `${field} must be a single valid document identifier.`);
  }
  return id;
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
export const createClub = onCall({ region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 }, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in before creating a club.");
  }
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError("failed-precondition", "Verify your email address before creating a club.");
  }

  const uid = request.auth.uid;
  const ownerEmail = normalizedEmail(request.auth.token.email);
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
      email: ownerEmail,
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
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in before inviting members.");
    }
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before inviting members.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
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
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in before accepting an invitation.");
    }
    const email = normalizedEmail(request.auth.token.email);
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before accepting an invitation.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const invitationId = requiredId(request.data?.invitationId, "invitationId");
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

export const updateClubMemberRole = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const targetUid = requiredId(request.data?.targetUid, "targetUid");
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
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const targetUid = requiredId(request.data?.targetUid, "targetUid");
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
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const invitationId = requiredId(request.data?.invitationId, "invitationId");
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
    await db.collection("clubs").doc(clubId).collection("auditLogs").add({
      action: "invitation.revoked", actorUid, targetUid: invitationId,
      createdAt: FieldValue.serverTimestamp(),
    });
    return { invitationId, status: "revoked" };
  },
);


const WEBSITE_TEXT_FIELDS = ["tagline", "about", "address", "phone", "email", "website", "facebook", "instagram"] as const;

function cleanWebsitePayload(value: unknown) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new HttpsError("invalid-argument", "Website content is required.");
  }
  const input = value as Record<string, unknown>;
  const result: Record<string, string> = {};
  for (const field of WEBSITE_TEXT_FIELDS) {
    const raw = input[field];
    if (raw === undefined || raw === null) {
      result[field] = "";
      continue;
    }
    if (typeof raw !== "string" || raw.length > 3000) {
      throw new HttpsError("invalid-argument", `${field} must be text under 3000 characters.`);
    }
    result[field] = raw.trim();
  }
  const name = input.name;
  if (typeof name !== "string" || name.trim().length < 2 || name.trim().length > 100) {
    throw new HttpsError("invalid-argument", "Club website name must contain 2–100 characters.");
  }
  result.name = name.trim();
  return result;
}

async function requireWebsiteEditor(clubId: string, uid: string) {
  const ref = db.collection("clubs").doc(clubId).collection("members").doc(uid);
  const snap = await ref.get();
  const role = snap.data()?.role;
  if (!snap.exists || snap.data()?.status !== "active" ||
      !["owner", "admin", "editor"].includes(role)) {
    throw new HttpsError("permission-denied", "You do not have permission to edit this website.");
  }
  return role as string;
}

export const saveClubWebsiteDraft = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const content = cleanWebsitePayload(request.data?.content);
    await requireWebsiteEditor(clubId, request.auth.uid);
    const clubRef = db.collection("clubs").doc(clubId);
    const club = await clubRef.get();
    if (!club.exists) throw new HttpsError("not-found", "Club not found.");
    await clubRef.collection("website").doc("draft").set({
      ...content,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: request.auth.uid,
    }, { merge: true });
    return { saved: true };
  },
);

export const publishClubWebsite = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const uid = request.auth.uid;
    const role = await requireWebsiteEditor(clubId, uid);
    if (!["owner", "admin"].includes(role)) {
      throw new HttpsError("permission-denied", "Only the owner or an administrator can publish the website.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const [clubSnap, draftSnap] = await Promise.all([
      clubRef.get(),
      clubRef.collection("website").doc("draft").get(),
    ]);
    if (!clubSnap.exists || !draftSnap.exists) {
      throw new HttpsError("failed-precondition", "Save website content before publishing.");
    }
    const club = clubSnap.data()!;
    const slug = requiredString(club.slug, "slug", 48);
    const draft = draftSnap.data()!;
    const publicRef = db.collection("publicSites").doc(slug);
    await db.runTransaction(async (tx) => {
      tx.set(publicRef, {
        clubId,
        slug,
        name: draft.name,
        tagline: draft.tagline ?? "",
        about: draft.about ?? "",
        address: draft.address ?? "",
        phone: draft.phone ?? "",
        email: draft.email ?? "",
        website: draft.website ?? "",
        facebook: draft.facebook ?? "",
        instagram: draft.instagram ?? "",
        published: true,
        publishedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.update(clubRef, {
        websitePublished: true,
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
    return { slug, published: true };
  },
);

export const unpublishClubWebsite = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const role = await requireWebsiteEditor(clubId, request.auth.uid);
    if (!["owner", "admin"].includes(role)) {
      throw new HttpsError("permission-denied", "Only the owner or an administrator can unpublish the website.");
    }
    const club = await db.collection("clubs").doc(clubId).get();
    if (!club.exists) throw new HttpsError("not-found", "Club not found.");
    const slug = requiredString(club.data()?.slug, "slug", 48);
    await db.collection("publicSites").doc(slug).update({
      published: false,
      unpublishedAt: FieldValue.serverTimestamp(),
    });
    await club.ref.update({ websitePublished: false, updatedAt: FieldValue.serverTimestamp() });
    return { slug, published: false };
  },
);


const TEAM_CATEGORIES = ["U7", "U9", "U11", "U13", "U15", "U17", "U19", "U21", "Senior", "Women"] as const;

export const createClubTeam = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const name = requiredString(request.data?.name, "name", 80);
    const category = requiredString(request.data?.category, "category", 16);
    const uid = request.auth.uid;
    const memberRef = db.collection("clubs").doc(clubId).collection("members").doc(uid);
    const member = await memberRef.get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin", "editor", "coach"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "You do not have permission to create teams.");
    }
    if (!TEAM_CATEGORIES.includes(category as typeof TEAM_CATEGORIES[number])) {
      throw new HttpsError("invalid-argument", "Unsupported team category.");
    }
    const teamRef = db.collection("clubs").doc(clubId).collection("teams").doc();
    await teamRef.create({
      name,
      category,
      status: "active",
      coachUids: member.data()?.role === "coach" ? [uid] : [],
      playerCount: 0,
      createdAt: FieldValue.serverTimestamp(),
      createdBy: uid,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { teamId: teamRef.id };
  },
);

export const updateClubTeamStatus = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const teamId = requiredId(request.data?.teamId, "teamId");
    const status = requiredString(request.data?.status, "status", 16);
    if (!["active", "archived"].includes(status)) {
      throw new HttpsError("invalid-argument", "Status must be active or archived.");
    }
    const uid = request.auth.uid;
    const member = await db.collection("clubs").doc(clubId).collection("members").doc(uid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin", "editor"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club managers and editors can archive teams.");
    }
    const teamRef = db.collection("clubs").doc(clubId).collection("teams").doc(teamId);
    const team = await teamRef.get();
    if (!team.exists) throw new HttpsError("not-found", "Team not found.");
    await teamRef.update({ status, updatedAt: FieldValue.serverTimestamp(), updatedBy: uid });
    return { teamId, status };
  },
);


export const registerClubPlayer = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const firstName = requiredString(request.data?.firstName, "firstName", 60);
    const lastName = requiredString(request.data?.lastName, "lastName", 60);
    const position = requiredString(request.data?.position, "position", 40);
    const teamId = requiredId(request.data?.teamId, "teamId");
    const birthYear = Number(request.data?.birthYear);
    const currentYear = new Date().getUTCFullYear();
    if (!Number.isInteger(birthYear) || birthYear < currentYear - 60 || birthYear > currentYear) {
      throw new HttpsError("invalid-argument", "Birth year is outside the supported range.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const member = await clubRef.collection("members").doc(request.auth.uid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin", "editor", "coach"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "You cannot register players for this club.");
    }
    const teamRef = clubRef.collection("teams").doc(teamId);
    const playerRef = clubRef.collection("players").doc();
    await db.runTransaction(async (tx) => {
      const team = await tx.get(teamRef);
      if (!team.exists || team.data()?.status !== "active") {
        throw new HttpsError("failed-precondition", "Select an active team.");
      }
      if (member.data()?.role === "coach" &&
          !((team.data()?.coachUids ?? []) as string[]).includes(request.auth!.uid)) {
        throw new HttpsError("permission-denied", "You are not assigned to this team.");
      }
      tx.create(playerRef, {
        firstName,
        lastName,
        birthYear,
        position,
        teamId,
        teamCategory: team.data()?.category ?? "",
        status: "active",
        guardianConsent: false,
        publicProfile: false,
        createdAt: FieldValue.serverTimestamp(),
        createdBy: request.auth!.uid,
      });
      tx.update(teamRef, {
        playerCount: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
    return { playerId: playerRef.id, publicProfile: false, guardianConsent: false };
  },
);


export const assignClubCoachToTeam = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const teamId = requiredId(request.data?.teamId, "teamId");
    const coachUid = requiredId(request.data?.coachUid, "coachUid");
    const actorUid = request.auth.uid;
    const clubRef = db.collection("clubs").doc(clubId);
    const [actorSnap, coachSnap, teamSnap] = await Promise.all([
      clubRef.collection("members").doc(actorUid).get(),
      clubRef.collection("members").doc(coachUid).get(),
      clubRef.collection("teams").doc(teamId).get(),
    ]);
    if (!actorSnap.exists || actorSnap.data()?.status !== "active" ||
        !["owner", "admin", "editor"].includes(actorSnap.data()?.role)) {
      throw new HttpsError("permission-denied", "You cannot assign coaches.");
    }
    if (!coachSnap.exists || coachSnap.data()?.status !== "active" ||
        coachSnap.data()?.role !== "coach") {
      throw new HttpsError("failed-precondition", "Selected user must be an active club coach.");
    }
    if (!teamSnap.exists || teamSnap.data()?.status !== "active") {
      throw new HttpsError("not-found", "Active team not found.");
    }
    await clubRef.collection("teams").doc(teamId).update({
      coachUids: FieldValue.arrayUnion(coachUid),
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: actorUid,
    });
    return { teamId, coachUid, assigned: true };
  },
);

export const createTrainingSession = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const teamId = requiredId(request.data?.teamId, "teamId");
    const title = requiredString(request.data?.title, "title", 100);
    const location = requiredString(request.data?.location, "location", 160);
    const startsAtMs = Number(request.data?.startsAtMs);
    const endsAtMs = Number(request.data?.endsAtMs);
    if (!Number.isFinite(startsAtMs) || !Number.isFinite(endsAtMs) ||
        endsAtMs <= startsAtMs || startsAtMs < Date.now() - 60_000 ||
        endsAtMs - startsAtMs > 4 * 60 * 60 * 1000) {
      throw new HttpsError("invalid-argument", "Training time range is invalid (maximum 4 hours).");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const [memberSnap, teamSnap] = await Promise.all([
      clubRef.collection("members").doc(request.auth.uid).get(),
      clubRef.collection("teams").doc(teamId).get(),
    ]);
    if (!memberSnap.exists || memberSnap.data()?.status !== "active" ||
        !["owner", "admin", "editor", "coach"].includes(memberSnap.data()?.role)) {
      throw new HttpsError("permission-denied", "You cannot schedule training sessions.");
    }
    if (!teamSnap.exists || teamSnap.data()?.status !== "active") {
      throw new HttpsError("failed-precondition", "Select an active team.");
    }
    const assignedCoaches = (teamSnap.data()?.coachUids ?? []) as string[];
    if (memberSnap.data()?.role === "coach" && !assignedCoaches.includes(request.auth.uid)) {
      throw new HttpsError("permission-denied", "You are not assigned to this team.");
    }
    const sessionRef = clubRef.collection("trainingSessions").doc();
    await sessionRef.create({
      teamId,
      teamCategory: teamSnap.data()?.category ?? "",
      title,
      location,
      startsAt: new Date(startsAtMs),
      endsAt: new Date(endsAtMs),
      status: "scheduled",
      createdBy: request.auth.uid,
      createdAt: FieldValue.serverTimestamp(),
    });
    return { sessionId: sessionRef.id };
  },
);


export const recordTrainingAttendance = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const sessionId = requiredId(request.data?.sessionId, "sessionId");
    const attendance = request.data?.attendance;
    if (!attendance || typeof attendance !== "object" || Array.isArray(attendance)) {
      throw new HttpsError("invalid-argument", "Attendance map is required.");
    }
    const entries = Object.entries(attendance as Record<string, unknown>);
    if (entries.length === 0 || entries.length > 100) {
      throw new HttpsError("invalid-argument", "Attendance must contain 1–100 players.");
    }
    for (const [playerId, status] of entries) {
      if (!/^[A-Za-z0-9_-]{1,128}$/.test(playerId) ||
          !["present", "absent", "excused", "late"].includes(String(status))) {
        throw new HttpsError("invalid-argument", "Invalid player attendance entry.");
      }
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const sessionRef = clubRef.collection("trainingSessions").doc(sessionId);
    const memberRef = clubRef.collection("members").doc(request.auth.uid);
    await db.runTransaction(async (tx) => {
      const [member, session] = await Promise.all([tx.get(memberRef), tx.get(sessionRef)]);
      if (!member.exists || member.data()?.status !== "active" ||
          !["owner", "admin", "coach"].includes(member.data()?.role)) {
        throw new HttpsError("permission-denied", "You cannot record attendance.");
      }
      if (!session.exists) throw new HttpsError("not-found", "Training session not found.");
      const role = member.data()?.role;
      const teamId = session.data()?.teamId as string;
      if (role === "coach") {
        const team = await tx.get(clubRef.collection("teams").doc(teamId));
        if (!team.exists || !((team.data()?.coachUids ?? []) as string[]).includes(request.auth!.uid)) {
          throw new HttpsError("permission-denied", "You are not assigned to this team.");
        }
      }
      const playerRefs = entries.map(([id]) => clubRef.collection("players").doc(id));
      const playerSnaps = await Promise.all(playerRefs.map((ref) => tx.get(ref)));
      for (const player of playerSnaps) {
        if (!player.exists || player.data()?.teamId !== teamId || player.data()?.status !== "active") {
          throw new HttpsError("failed-precondition", "All players must be active members of this session's team.");
        }
      }
      const attendanceRef = sessionRef.collection("attendance").doc("roster");
      tx.set(attendanceRef, {
        entries: Object.fromEntries(entries),
        recordedBy: request.auth!.uid,
        recordedAt: FieldValue.serverTimestamp(),
      });
    });
    return { recorded: entries.length };
  },
);

export const saveClubCoachProfile = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const coachUid = requiredId(request.data?.coachUid, "coachUid");
    const bio = typeof request.data?.bio === "string" ? request.data.bio.trim() : "";
    const qualification = typeof request.data?.qualification === "string" ? request.data.qualification.trim() : "";
    const license = typeof request.data?.license === "string" ? request.data.license.trim() : "";
    if (bio.length > 1500 || qualification.length > 300 || license.length > 120) {
      throw new HttpsError("invalid-argument", "Coach profile fields exceed allowed length.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const [actor, coach] = await Promise.all([
      clubRef.collection("members").doc(request.auth.uid).get(),
      clubRef.collection("members").doc(coachUid).get(),
    ]);
    if (!actor.exists || actor.data()?.status !== "active" ||
        !["owner", "admin"].includes(actor.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club managers can edit coach profiles.");
    }
    if (!coach.exists || coach.data()?.status !== "active" || coach.data()?.role !== "coach") {
      throw new HttpsError("not-found", "Active coach not found.");
    }
    await clubRef.collection("coachProfiles").doc(coachUid).set({
      coachUid, bio, qualification, license,
      updatedBy: request.auth.uid,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    return { saved: true, coachUid };
  },
);


export const createClubMatch = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const teamId = requiredId(request.data?.teamId, "teamId");
    const opponent = requiredString(request.data?.opponent, "opponent", 100);
    const venue = requiredString(request.data?.venue, "venue", 160);
    const competition = typeof request.data?.competition === "string" ? request.data.competition.trim().slice(0, 100) : "";
    const seasonId = typeof request.data?.seasonId === "string" && request.data.seasonId.trim()
      ? requiredId(request.data.seasonId, "seasonId") : "";
    const kickoffMs = Number(request.data?.kickoffMs);
    if (!Number.isFinite(kickoffMs) || kickoffMs < Date.now() - 60_000) {
      throw new HttpsError("invalid-argument", "Match kickoff must be a valid future date.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const [member, team] = await Promise.all([
      clubRef.collection("members").doc(request.auth.uid).get(),
      clubRef.collection("teams").doc(teamId).get(),
    ]);
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin", "editor", "coach"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "You cannot schedule matches.");
    }
    if (!team.exists || team.data()?.status !== "active") {
      throw new HttpsError("failed-precondition", "Select an active team.");
    }
    if (member.data()?.role === "coach" &&
        !((team.data()?.coachUids ?? []) as string[]).includes(request.auth.uid)) {
      throw new HttpsError("permission-denied", "You are not assigned to this team.");
    }
    let seasonName = "";
    if (seasonId) {
      const season = await clubRef.collection("seasons").doc(seasonId).get();
      if (!season.exists || season.data()?.status !== "active") {
        throw new HttpsError("failed-precondition", "Selected season is not active.");
      }
      seasonName = String(season.data()?.name ?? "");
    }
    const matchRef = clubRef.collection("matches").doc();
    await matchRef.create({
      teamId, teamName: team.data()?.name ?? "", teamCategory: team.data()?.category ?? "",
      opponent, venue, competition, seasonId, seasonName,
      kickoff: new Date(kickoffMs),
      status: "scheduled",
      createdBy: request.auth.uid,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { matchId: matchRef.id };
  },
);

export const recordClubMatchResult = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const matchId = requiredId(request.data?.matchId, "matchId");
    const homeScore = Number(request.data?.homeScore);
    const awayScore = Number(request.data?.awayScore);
    if (!Number.isInteger(homeScore) || !Number.isInteger(awayScore) ||
        homeScore < 0 || awayScore < 0 || homeScore > 99 || awayScore > 99) {
      throw new HttpsError("invalid-argument", "Scores must be whole numbers from 0 to 99.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const matchRef = clubRef.collection("matches").doc(matchId);
    const memberRef = clubRef.collection("members").doc(request.auth.uid);
    await db.runTransaction(async (tx) => {
      const [member, match] = await Promise.all([tx.get(memberRef), tx.get(matchRef)]);
      if (!member.exists || member.data()?.status !== "active" ||
          !["owner", "admin", "editor", "coach"].includes(member.data()?.role)) {
        throw new HttpsError("permission-denied", "You cannot record match results.");
      }
      if (!match.exists) throw new HttpsError("not-found", "Match not found.");
      const role = member.data()?.role;
      if (role === "coach") {
        const team = await tx.get(clubRef.collection("teams").doc(match.data()?.teamId as string));
        if (!team.exists || !((team.data()?.coachUids ?? []) as string[]).includes(request.auth!.uid)) {
          throw new HttpsError("permission-denied", "You are not assigned to this team.");
        }
      }
      tx.update(matchRef, {
        homeScore, awayScore,
        status: "completed",
        resultRecordedBy: request.auth!.uid,
        resultRecordedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
    return { matchId, homeScore, awayScore, status: "completed" };
  },
);


export const recordPlayerMatchPerformance = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const clubId = requiredId(request.data?.clubId, "clubId");
    const matchId = requiredId(request.data?.matchId, "matchId");
    const playerId = requiredId(request.data?.playerId, "playerId");
    const minutes = Number(request.data?.minutes);
    const goals = Number(request.data?.goals);
    const assists = Number(request.data?.assists);
    const yellowCards = Number(request.data?.yellowCards ?? 0);
    const redCards = Number(request.data?.redCards ?? 0);
    const isMvp = request.data?.isMvp === true;
    const values = [minutes, goals, assists, yellowCards, redCards];
    if (values.some((v) => !Number.isInteger(v)) ||
        minutes < 0 || minutes > 150 || goals < 0 || goals > 20 ||
        assists < 0 || assists > 20 || yellowCards < 0 || yellowCards > 2 ||
        redCards < 0 || redCards > 1) {
      throw new HttpsError("invalid-argument", "Performance values are outside valid limits.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const matchRef = clubRef.collection("matches").doc(matchId);
    const playerRef = clubRef.collection("players").doc(playerId);
    const memberRef = clubRef.collection("members").doc(request.auth.uid);
    const performanceRef = matchRef.collection("playerPerformance").doc(playerId);
    await db.runTransaction(async (tx) => {
      const [member, match, player, previous] = await Promise.all([
        tx.get(memberRef), tx.get(matchRef), tx.get(playerRef), tx.get(performanceRef),
      ]);
      if (!member.exists || member.data()?.status !== "active" ||
          !["owner", "admin", "editor", "coach"].includes(member.data()?.role)) {
        throw new HttpsError("permission-denied", "You cannot record player performance.");
      }
      if (!match.exists || match.data()?.status !== "completed") {
        throw new HttpsError("failed-precondition", "Performance can only be recorded for a completed match.");
      }
      if (!player.exists || player.data()?.status !== "active" ||
          player.data()?.teamId !== match.data()?.teamId) {
        throw new HttpsError("failed-precondition", "Player must belong to the match team and be active.");
      }
      if (member.data()?.role === "coach") {
        const team = await tx.get(clubRef.collection("teams").doc(match.data()?.teamId as string));
        if (!team.exists || !((team.data()?.coachUids ?? []) as string[]).includes(request.auth!.uid)) {
          throw new HttpsError("permission-denied", "You are not assigned to this team.");
        }
      }
      const old = previous.data() ?? {};
      const delta = {
        appearances: previous.exists ? 0 : 1,
        minutes: minutes - Number(old.minutes ?? 0),
        goals: goals - Number(old.goals ?? 0),
        assists: assists - Number(old.assists ?? 0),
        yellowCards: yellowCards - Number(old.yellowCards ?? 0),
        redCards: redCards - Number(old.redCards ?? 0),
        mvpAwards: (isMvp ? 1 : 0) - (old.isMvp === true ? 1 : 0),
      };
      tx.set(performanceRef, {
        playerId, teamId: match.data()?.teamId,
        minutes, goals, assists, yellowCards, redCards, isMvp,
        updatedBy: actorUid,
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.set(playerRef, {
        stats: {
          appearances: FieldValue.increment(delta.appearances),
          minutes: FieldValue.increment(delta.minutes),
          goals: FieldValue.increment(delta.goals),
          assists: FieldValue.increment(delta.assists),
          yellowCards: FieldValue.increment(delta.yellowCards),
          redCards: FieldValue.increment(delta.redCards),
          mvpAwards: FieldValue.increment(delta.mvpAwards),
        },
        statsUpdatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    });
    return { saved: true, playerId, matchId };
  },
);


export const createClubSeason = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const clubId = requiredId(request.data?.clubId, "clubId");
    const name = requiredString(request.data?.name, "name", 100);
    const startsAtMs = Number(request.data?.startsAtMs);
    const endsAtMs = Number(request.data?.endsAtMs);
    if (!Number.isFinite(startsAtMs) || !Number.isFinite(endsAtMs) ||
        endsAtMs <= startsAtMs || endsAtMs - startsAtMs > 370 * 24 * 60 * 60 * 1000) {
      throw new HttpsError("invalid-argument", "Season dates are invalid (maximum 370 days).");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const member = await clubRef.collection("members").doc(actorUid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin", "editor"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club managers can create seasons.");
    }
    const seasonRef = clubRef.collection("seasons").doc();
    await seasonRef.create({
      name,
      startsAt: new Date(startsAtMs),
      endsAt: new Date(endsAtMs),
      status: "active",
      createdBy: actorUid,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { seasonId: seasonRef.id };
  },
);

export const closeClubSeason = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const seasonId = requiredId(request.data?.seasonId, "seasonId");
    const clubRef = db.collection("clubs").doc(clubId);
    const member = await clubRef.collection("members").doc(request.auth.uid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club owners and admins can close a season.");
    }
    const seasonRef = clubRef.collection("seasons").doc(seasonId);
    const season = await seasonRef.get();
    if (!season.exists) throw new HttpsError("not-found", "Season not found.");
    await seasonRef.update({ status: "closed", closedAt: FieldValue.serverTimestamp(), closedBy: request.auth.uid });
    return { seasonId, status: "closed" };
  },
);


export const createMultiClubLeague = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const clubId = requiredId(request.data?.clubId, "clubId");
    const name = requiredString(request.data?.name, "name", 120);
    const category = requiredString(request.data?.category, "category", 40);
    const season = requiredString(request.data?.season, "season", 40);
    const startsAtMs = Number(request.data?.startsAtMs);
    const endsAtMs = Number(request.data?.endsAtMs);
    if (!Number.isFinite(startsAtMs) || !Number.isFinite(endsAtMs) ||
        endsAtMs <= startsAtMs || endsAtMs - startsAtMs > 370 * 24 * 60 * 60 * 1000) {
      throw new HttpsError("invalid-argument", "League dates are invalid.");
    }
    const clubRef = db.collection("clubs").doc(clubId);
    const member = await clubRef.collection("members").doc(actorUid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club owners and admins can create a league.");
    }
    const club = await clubRef.get();
    if (!club.exists) throw new HttpsError("not-found", "Club not found.");
    const leagueRef = db.collection("leagues").doc();
    await leagueRef.create({
      name, category, season,
      organizerClubId: clubId,
      organizerClubName: String(club.data()?.name ?? ""),
      createdBy: actorUid,
      participatingClubIds: [clubId],
      participatingTeams: [],
      startsAt: new Date(startsAtMs),
      endsAt: new Date(endsAtMs),
      status: "registration",
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { leagueId: leagueRef.id };
  },
);

export const registerTeamForLeague = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const leagueId = requiredId(request.data?.leagueId, "leagueId");
    const clubId = requiredId(request.data?.clubId, "clubId");
    const teamId = requiredId(request.data?.teamId, "teamId");
    const leagueRef = db.collection("leagues").doc(leagueId);
    const clubRef = db.collection("clubs").doc(clubId);
    const [member, team, league] = await Promise.all([
      clubRef.collection("members").doc(actorUid).get(),
      clubRef.collection("teams").doc(teamId).get(),
      leagueRef.get(),
    ]);
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only club owners and admins can register a team.");
    }
    if (!team.exists || team.data()?.status !== "active") {
      throw new HttpsError("not-found", "Active team not found.");
    }
    if (!league.exists || league.data()?.status !== "registration") {
      throw new HttpsError("failed-precondition", "League registration is closed.");
    }
    if (league.data()?.category !== team.data()?.category) {
      throw new HttpsError("failed-precondition", "Team category does not match this league.");
    }
    const teamEntry = {
      clubId, clubName: String((await clubRef.get()).data()?.name ?? ""),
      teamId, teamName: String(team.data()?.name ?? ""),
      category: String(team.data()?.category ?? ""),
      registeredAt: new Date(),
      registeredBy: actorUid,
    };
    await db.runTransaction(async (tx) => {
      const fresh = await tx.get(leagueRef);
      if (!fresh.exists || fresh.data()?.status !== "registration") {
        throw new HttpsError("failed-precondition", "League registration is closed.");
      }
      const teams = (fresh.data()?.participatingTeams ?? []) as Array<{clubId:string;teamId:string}>;
      if (teams.some((t) => t.clubId === clubId && t.teamId === teamId)) {
        throw new HttpsError("already-exists", "This team is already registered.");
      }
      tx.update(leagueRef, {
        participatingTeams: FieldValue.arrayUnion(teamEntry),
        participatingClubIds: FieldValue.arrayUnion(clubId),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
    return { registered: true, leagueId, teamId };
  },
);

export const createLeagueFixture = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const leagueId = requiredId(request.data?.leagueId, "leagueId");
    const homeClubId = requiredId(request.data?.homeClubId, "homeClubId");
    const homeTeamId = requiredId(request.data?.homeTeamId, "homeTeamId");
    const awayClubId = requiredId(request.data?.awayClubId, "awayClubId");
    const awayTeamId = requiredId(request.data?.awayTeamId, "awayTeamId");
    const kickoffMs = Number(request.data?.kickoffMs);
    if (homeClubId === awayClubId && homeTeamId === awayTeamId) {
      throw new HttpsError("invalid-argument", "A team cannot play against itself.");
    }
    if (!Number.isFinite(kickoffMs)) throw new HttpsError("invalid-argument", "Invalid kickoff.");
    const leagueRef = db.collection("leagues").doc(leagueId);
    const homeRef = db.collection("clubs").doc(homeClubId);
    const awayRef = db.collection("clubs").doc(awayClubId);
    const league = await leagueRef.get();
    if (!league.exists) throw new HttpsError("not-found", "League not found.");
    const organizerClubId = String(league.data()?.organizerClubId ?? "");
    const [organizerMember, homeTeam, awayTeam] = await Promise.all([
      db.collection("clubs").doc(organizerClubId).collection("members").doc(actorUid).get(),
      homeRef.collection("teams").doc(homeTeamId).get(),
      awayRef.collection("teams").doc(awayTeamId).get(),
    ]);
    if (!league.exists || league.data()?.status !== "active") {
      throw new HttpsError("failed-precondition", "League is not active.");
    }
    const organizer = organizerMember.exists && organizerMember.data()?.status === "active" &&
      ["owner", "admin"].includes(organizerMember.data()?.role);
    if (!organizer) throw new HttpsError("permission-denied", "Only the organizer club can schedule league fixtures.");
    const participants = (league.data()?.participatingTeams ?? []) as Array<{clubId:string;teamId:string}>;
    const hasHome = participants.some((t) => t.clubId === homeClubId && t.teamId === homeTeamId);
    const hasAway = participants.some((t) => t.clubId === awayClubId && t.teamId === awayTeamId);
    if (!hasHome || !hasAway || !homeTeam.exists || !awayTeam.exists ||
        homeTeam.data()?.status !== "active" || awayTeam.data()?.status !== "active") {
      throw new HttpsError("failed-precondition", "Both teams must be registered in this league.");
    }
    const fixtureRef = leagueRef.collection("fixtures").doc();
    await fixtureRef.create({
      homeClubId, homeTeamId, homeTeamName: homeTeam.data()?.name ?? "",
      awayClubId, awayTeamId, awayTeamName: awayTeam.data()?.name ?? "",
      kickoff: new Date(kickoffMs), status: "scheduled",
      createdBy: actorUid, createdAt: FieldValue.serverTimestamp(),
    });
    return { fixtureId: fixtureRef.id };
  },
);

export const recordLeagueFixtureResult = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const actorUid = request.auth.uid;
    const leagueId = requiredId(request.data?.leagueId, "leagueId");
    const fixtureId = requiredId(request.data?.fixtureId, "fixtureId");
    const homeScore = Number(request.data?.homeScore);
    const awayScore = Number(request.data?.awayScore);
    if (!Number.isInteger(homeScore) || !Number.isInteger(awayScore) ||
        homeScore < 0 || awayScore < 0 || homeScore > 99 || awayScore > 99) {
      throw new HttpsError("invalid-argument", "Scores must be whole numbers from 0 to 99.");
    }
    const leagueRef = db.collection("leagues").doc(leagueId);
    const fixtureRef = leagueRef.collection("fixtures").doc(fixtureId);
    await db.runTransaction(async (tx) => {
      const [league, fixture] = await Promise.all([tx.get(leagueRef), tx.get(fixtureRef)]);
      if (!league.exists || league.data()?.status !== "active") {
        throw new HttpsError("failed-precondition", "League is not active.");
      }
      if (!fixture.exists) throw new HttpsError("not-found", "Fixture not found.");
      const data = fixture.data()!;
      const homeMemberRef = db.collection("clubs").doc(data.homeClubId as string).collection("members").doc(actorUid);
      const awayMemberRef = db.collection("clubs").doc(data.awayClubId as string).collection("members").doc(actorUid);
      const [homeMember, awayMember] = await Promise.all([tx.get(homeMemberRef), tx.get(awayMemberRef)]);
      const canManage = [homeMember, awayMember].some((m) =>
        m.exists && m.data()?.status === "active" && ["owner", "admin"].includes(m.data()?.role));
      if (!canManage) throw new HttpsError("permission-denied", "A participating club owner or admin must record the result.");
      tx.update(fixtureRef, {
        homeScore, awayScore, status: "completed",
        resultRecordedBy: actorUid,
        resultRecordedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
    return { fixtureId, homeScore, awayScore, status: "completed" };
  },
);


export const activateMultiClubLeague = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const leagueId = requiredId(request.data?.leagueId, "leagueId");
    const leagueRef = db.collection("leagues").doc(leagueId);
    const league = await leagueRef.get();
    if (!league.exists) throw new HttpsError("not-found", "League not found.");
    const organizerClubId = String(league.data()?.organizerClubId ?? "");
    const member = await db.collection("clubs").doc(organizerClubId).collection("members").doc(request.auth.uid).get();
    if (!member.exists || member.data()?.status !== "active" ||
        !["owner", "admin"].includes(member.data()?.role)) {
      throw new HttpsError("permission-denied", "Only the organizer club can activate this league.");
    }
    if (league.data()?.status !== "registration") {
      throw new HttpsError("failed-precondition", "League is not in registration status.");
    }
    const teams = (league.data()?.participatingTeams ?? []) as unknown[];
    if (teams.length < 2) throw new HttpsError("failed-precondition", "At least two teams are required.");
    await leagueRef.update({ status: "active", activatedAt: FieldValue.serverTimestamp(), activatedBy: request.auth.uid, updatedAt: FieldValue.serverTimestamp() });
    return { leagueId, status: "active" };
  },
);


// League reads must go through this member-scoped callable. Never return
// creator IDs, audit metadata, or other clubs' private member records.
export const getClubLeagueWorkspace = onCall(
  { region: "europe-west1", enforceAppCheck: true, minInstances: 0, maxInstances: 2 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (request.auth.token.email_verified !== true) {
      throw new HttpsError("failed-precondition", "Verify your email before continuing.");
    }
    const clubId = requiredId(request.data?.clubId, "clubId");
    const requestedLeagueId = request.data?.leagueId == null
      ? null : requiredId(request.data.leagueId, "leagueId");
    const uid = request.auth.uid;
    return db.runTransaction(async (tx) => {
      const member = await tx.get(db.collection("clubs").doc(clubId).collection("members").doc(uid));
      if (!member.exists || member.data()?.status !== "active") {
        throw new HttpsError("permission-denied", "You are not an active member of this club.");
      }
      const snapshot = await tx.get(db.collection("leagues")
        .where("participatingClubIds", "array-contains", clubId).limit(101));
      const docs = snapshot.docs.slice(0, 100);
      const selected = docs.find(doc => doc.id === requestedLeagueId) ?? docs[0];
      const leagues = docs.map(doc => {
        const d = doc.data();
        const participatingTeams = (Array.isArray(d.participatingTeams) ? d.participatingTeams : [])
          .map(t => ({
            clubId: String(t.clubId ?? ""), clubName: String(t.clubName ?? ""),
            teamId: String(t.teamId ?? ""), teamName: String(t.teamName ?? ""),
            category: String(t.category ?? ""),
          }));
        return {
          id: doc.id, name: String(d.name ?? ""), category: String(d.category ?? ""),
          season: String(d.season ?? ""), status: String(d.status ?? ""),
          organizerClubId: String(d.organizerClubId ?? ""), participatingTeams,
        };
      });
      const fixtureSnapshot = selected
        ? await tx.get(selected.ref.collection("fixtures").orderBy("kickoff").limit(1001))
        : null;
      const fixtures = (fixtureSnapshot?.docs ?? []).slice(0, 1000).map(doc => {
        const d = doc.data();
        return {
          id: doc.id, homeClubId: String(d.homeClubId ?? ""), homeTeamId: String(d.homeTeamId ?? ""),
          homeTeamName: String(d.homeTeamName ?? ""), awayClubId: String(d.awayClubId ?? ""),
          awayTeamId: String(d.awayTeamId ?? ""), awayTeamName: String(d.awayTeamName ?? ""),
          kickoffMs: d.kickoff?.toMillis?.() ?? null, status: String(d.status ?? ""),
          homeScore: Number.isInteger(d.homeScore) ? d.homeScore : null,
          awayScore: Number.isInteger(d.awayScore) ? d.awayScore : null,
        };
      });
      return { leagues, selectedLeagueId: selected?.id ?? null, fixtures,
        truncated: snapshot.size > 100 || (fixtureSnapshot?.size ?? 0) > 1000 };
    });
  },
);
