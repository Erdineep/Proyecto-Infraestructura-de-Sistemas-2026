#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
#include <semaphore.h>
#include <unistd.h>

#define NUM_COCINEROS 5
#define NUM_MOZOS 10
#define CAPACIDAD_BARRA 8
#define TOTAL_PLATOS 50

// --- Variables compartidas ---
int platos_en_barra = 0;
int platos_entregados = 0;
int sistema_activo = 1; // Flag para señalizar que el sistema terminó

// --- Semáforos ---
sem_t espacios_libres;    // Cuántos lugares quedan en la barra (init: 8)
sem_t platos_disponibles; // Cuántos platos hay listos en la barra (init: 0)
sem_t mutex;              // Exclusión mutua: solo un mozo accede a la barra a la vez (init: 1)

// --- Función de los cocineros ---
void *cocinero(void *arg) {
    int id = *((int *)arg);

    while (1) {
        // Verifica si el sistema terminó antes de preparar otro plato
        sem_wait(&mutex);
        if (!sistema_activo) {
            sem_post(&mutex);
            break;
        }
        sem_post(&mutex);

        // Simula el tiempo de preparación (hasta 3 segundos)
        sleep(rand() % 3 + 1);
        printf("Cocinero %d preparó un plato\n", id);

        // Espera a que haya lugar en la barra
        sem_wait(&espacios_libres);

        // Verifica nuevamente si el sistema terminó mientras esperaba
        sem_wait(&mutex);
        if (!sistema_activo) {
            sem_post(&mutex);
            sem_post(&espacios_libres); // Devuelve el espacio que tomó
            break;
        }
        platos_en_barra++;
        printf("Cocinero %d dejó un plato en la barra (platos en barra: %d)\n", id, platos_en_barra);
        sem_post(&mutex);

        // Avisa que hay un plato disponible para los mozos
        sem_post(&platos_disponibles);
    }

    return NULL;
}

// --- Función de los mozos ---
void *mozo(void *arg) {
    int id = *((int *)arg);

    while (1) {
        // Espera a que haya un plato disponible en la barra
        sem_wait(&platos_disponibles);

        // Toma el mutex: solo un mozo entra a la barra a la vez
        sem_wait(&mutex);

        // Verifica si el sistema terminó mientras esperaba
        if (!sistema_activo) {
            sem_post(&mutex);
            break;
        }

        platos_en_barra--;
        platos_entregados++;
        int entregados_ahora = platos_entregados;
        printf("Mozo %d retiró un plato de la barra (platos en barra: %d)\n", id, platos_en_barra);

        // Si llegamos a 50, marcamos el sistema como terminado y despertamos
        // a todos los threads que puedan estar bloqueados en semáforos
        if (platos_entregados >= TOTAL_PLATOS) {
            sistema_activo = 0;
            // Despertamos a cocineros bloqueados en espacios_libres
            for (int i = 0; i < NUM_COCINEROS; i++)
                sem_post(&espacios_libres);
            // Despertamos a mozos bloqueados en platos_disponibles
            for (int i = 0; i < NUM_MOZOS; i++)
                sem_post(&platos_disponibles);
        }

        sem_post(&mutex);

        // Avisa que hay un espacio libre en la barra
        sem_post(&espacios_libres);

        // Simula el tiempo de entrega (hasta 2 segundos)
        sleep(rand() % 2 + 1);
        printf("Mozo %d está entregando el plato\n", id);

        if (entregados_ahora >= TOTAL_PLATOS)
            break;
    }

    return NULL;
}

int main() {
    pthread_t threads_cocineros[NUM_COCINEROS];
    pthread_t threads_mozos[NUM_MOZOS];
    int ids_cocineros[NUM_COCINEROS];
    int ids_mozos[NUM_MOZOS];

    // Inicialización de semáforos
    sem_init(&espacios_libres, 0, CAPACIDAD_BARRA); // 8 espacios disponibles
    sem_init(&platos_disponibles, 0, 0);             // 0 platos al inicio
    sem_init(&mutex, 0, 1);                          // mutex libre

    // Crear threads de cocineros
    for (int i = 0; i < NUM_COCINEROS; i++) {
        ids_cocineros[i] = i + 1;
        pthread_create(&threads_cocineros[i], NULL, cocinero, &ids_cocineros[i]);
    }

    // Crear threads de mozos
    for (int i = 0; i < NUM_MOZOS; i++) {
        ids_mozos[i] = i + 1;
        pthread_create(&threads_mozos[i], NULL, mozo, &ids_mozos[i]);
    }

    // Esperar a que terminen todos los threads
    for (int i = 0; i < NUM_COCINEROS; i++)
        pthread_join(threads_cocineros[i], NULL);
    for (int i = 0; i < NUM_MOZOS; i++)
        pthread_join(threads_mozos[i], NULL);

    // Destruir semáforos
    sem_destroy(&espacios_libres);
    sem_destroy(&platos_disponibles);
    sem_destroy(&mutex);

    printf("\nSistema finalizado. Total de platos entregados: %d\n", platos_entregados);
    return 0;
}
