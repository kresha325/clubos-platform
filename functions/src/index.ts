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
