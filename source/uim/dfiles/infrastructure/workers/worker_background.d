module uim.dfiles.infrastructure.workers.worker_background;

import vibe.core.core : runWorkerTaskH;
import vibe.core.task : Task;
import uim.dfiles.ports.services.background;

/// Uses vibe.d's worker threads, one per CPU core, which also limits how much runs at once.
final class WorkerBackground : Background
{
    private static struct Job
    {
        void delegate() work;
        Exception error;
    }

    void run(scope void delegate() work)
    {
        if (Task.getThis() == Task.init) // no other requests to consider
        {
            work();
            return;
        }
        auto job = new Job(work);
        // Only one of the two sides uses the job at a time: this one waits until the worker is done
        runWorkerTaskH(&perform, cast(shared) job).joinUninterruptible();
        if (job.error !is null) throw job.error;
    }

    private static void perform(shared(Job)* handed) nothrow
    {
        auto job = cast(Job*) handed;
        try job.work();
        catch (Exception e) job.error = e;
    }
}
