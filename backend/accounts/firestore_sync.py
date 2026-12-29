from firebase_admin import firestore

from accounts.authentication import initialize_firebase_admin


def _get_client():
    initialize_firebase_admin()
    return firestore.client()


def get_user_from_firestore(firebase_uid):
    doc = _get_client().collection('users').document(firebase_uid).get()
    return doc.to_dict() if doc.exists else {}


def upsert_user_to_firestore(firebase_uid, user_data):
    _get_client().collection('users').document(firebase_uid).set(user_data, merge=True)


def get_vendor_from_firestore(firebase_uid):
    doc = _get_client().collection('vendors').document(firebase_uid).get()
    return doc.to_dict() if doc.exists else {}


def upsert_vendor_to_firestore(firebase_uid, vendor_data):
    """
    Store vendor data in the root Firestore `vendors` collection.

    Collection layout:
    - vendors/{firebase_uid}
    """
    _get_client().collection('vendors').document(firebase_uid).set(vendor_data)


def get_planner_from_firestore(firebase_uid):
    """
    Retrieve planner profile from Firestore.
    
    Collection layout:
    - planner/{firebase_uid}
    """
    doc = _get_client().collection('planner').document(firebase_uid).get()
    return doc.to_dict() if doc.exists else {}


def upsert_planner_to_firestore(firebase_uid, planner_data):
    """
    Store planner profile data in Firestore.

    Collection layout:
    - planner/{firebase_uid}
    """
    _get_client().collection('planner').document(firebase_uid).set(planner_data, merge=True)


def upsert_planner_package_to_firestore(firebase_uid, package_id, package_data):
    """
    Store individual planner packages in Firestore.

    Collection layout:
    - planner/{firebase_uid}/packages/{package_id}
    """
    _get_client().collection('planner').document(firebase_uid).collection('packages').document(package_id).set(
        package_data, merge=True
    )


def get_planner_packages_from_firestore(firebase_uid):
    """
    Retrieve all package documents for a planner from Firestore.

    Collection layout:
    - planner/{firebase_uid}/packages/{package_id}
    """
    docs = (
        _get_client()
        .collection('planner')
        .document(firebase_uid)
        .collection('packages')
        .stream()
    )

    packages = []
    for doc in docs:
        item = doc.to_dict() or {}
        item.setdefault('packageId', doc.id)
        packages.append(item)
    return packages


def get_planner_package_from_firestore(firebase_uid, package_id):
    """
    Retrieve a single planner package document from Firestore.

    Collection layout:
    - planner/{firebase_uid}/packages/{package_id}
    """
    doc = (
        _get_client()
        .collection('planner')
        .document(firebase_uid)
        .collection('packages')
        .document(package_id)
        .get()
    )
    return doc.to_dict() if doc.exists else {}


def delete_planner_package_from_firestore(firebase_uid, package_id):
    """Delete a planner package document from Firestore."""
    (
        _get_client()
        .collection('planner')
        .document(firebase_uid)
        .collection('packages')
        .document(package_id)
        .delete()
    )
