from django.core.management.base import BaseCommand, CommandError

from plans.firestore_sync import sync_plans_to_firestore


class Command(BaseCommand):
    help = 'Sync active plans from Django DB to Firestore root collection `plans`.'

    def handle(self, *args, **options):
        try:
            grouped = sync_plans_to_firestore()
        except Exception as exc:
            raise CommandError(f'Failed to sync plans to Firestore: {exc}') from exc

        vendors_count = len(grouped.get('vendors', []))
        planners_count = len(grouped.get('planners', []))
        total_count = vendors_count + planners_count

        self.stdout.write(
            self.style.SUCCESS(
                f'Successfully synced {total_count} plans to Firestore '
                f'(vendors={vendors_count}, planners={planners_count}).'
            )
        )
